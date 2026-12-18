resource "azurerm_service_plan" "this" {
  name                = local.names.plan
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  os_type             = "Linux"
  sku_name            = "FC1" # Flex Consumption: scale to zero, VNet integration
  tags                = local.tags
}

resource "azurerm_function_app_flex_consumption" "this" {
  name                = local.names.function_app
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  service_plan_id     = azurerm_service_plan.this.id

  runtime_name           = "python"
  runtime_version        = "3.11"
  maximum_instance_count = var.maximum_instance_count
  instance_memory_in_mb  = var.instance_memory_in_mb

  # Deployment package lives in a private blob container, read with the user-assigned identity.
  storage_container_type            = "blobContainer"
  storage_container_endpoint        = "${azurerm_storage_account.this.primary_blob_endpoint}${local.deployment_container}"
  storage_authentication_type       = "UserAssignedIdentity"
  storage_user_assigned_identity_id = azurerm_user_assigned_identity.app.id

  identity {
    type         = "SystemAssigned, UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }

  # Outbound through the spoke (hub firewall) so storage/Key Vault are reached via private endpoints.
  virtual_network_subnet_id = var.integration_subnet_id
  https_only                = true

  # Inbound: Event Grid must call /runtime/webhooks/blobs on the public hostname, so public access
  # stays on but is DENY by default with only the AzureEventGrid service tag allowed.
  # See .devops/DEPLOYMENT.md "Open items" (client-a policy exception or alternative design).
  public_network_access_enabled = true

  site_config {
    ip_restriction_default_action     = "Deny"
    scm_ip_restriction_default_action = "Deny"
    scm_use_main_ip_restriction       = false

    ip_restriction {
      name        = "allow-eventgrid"
      action      = "Allow"
      priority    = 100
      service_tag = "AzureEventGrid"
    }

    dynamic "scm_ip_restriction" {
      for_each = var.scm_allowed_cidrs
      content {
        name       = "allow-deploy-${scm_ip_restriction.key}"
        action     = "Allow"
        priority   = 100 + scm_ip_restriction.key
        ip_address = scm_ip_restriction.value
      }
    }
  }

  app_settings = {
    # Identity-based host storage (connection name "AzureWebJobsStorage" in function_app.py).
    "AzureWebJobsStorage__accountName" = azurerm_storage_account.this.name
    "AzureWebJobsStorage__credential"  = "managedidentity"
    "AzureWebJobsStorage__clientId"    = azurerm_user_assigned_identity.app.client_id

    # daily_summary uses DefaultAzureCredential against this endpoint.
    "STORAGE_ACCOUNT_URL" = azurerm_storage_account.this.primary_blob_endpoint
    "AZURE_CLIENT_ID"     = azurerm_user_assigned_identity.app.client_id

    "APPROVAL_THRESHOLD"  = var.approval_threshold
    "APPROVED_VENDORS"    = var.approved_vendors
    "PROCESSED_CONTAINER" = local.processed_container

    # Secret by reference only.
    "APPROVAL_WEBHOOK_URL" = "@Microsoft.KeyVault(VaultName=${azurerm_key_vault.this.name};SecretName=${var.approval_webhook_secret_name})"

    # App Insights with Entra auth (local auth disabled on the component).
    "APPLICATIONINSIGHTS_CONNECTION_STRING"     = azurerm_application_insights.this.connection_string
    "APPLICATIONINSIGHTS_AUTHENTICATION_STRING" = "ClientId=${azurerm_user_assigned_identity.app.client_id};Authorization=AAD"
  }

  tags = local.tags

  depends_on = [
    azurerm_role_assignment.storage,
    azurerm_storage_container.this,
  ]
}

resource "azurerm_monitor_diagnostic_setting" "function_app" {
  name                       = "diag-to-central-law"
  target_resource_id         = azurerm_function_app_flex_consumption.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "FunctionAppLogs"
  }
}
