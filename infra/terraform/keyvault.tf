data "azurerm_client_config" "current" {}

# Holds APPROVAL-WEBHOOK-URL. The secret VALUE is set out of band (az keyvault secret set), never in Terraform.
resource "azurerm_key_vault" "this" {
  name                          = local.names.key_vault
  location                      = azurerm_resource_group.this.location
  resource_group_name           = azurerm_resource_group.this.name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "standard"
  enable_rbac_authorization     = true
  public_network_access_enabled = false
  purge_protection_enabled      = var.key_vault_purge_protection
  soft_delete_retention_days    = 90

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  tags = local.tags
}

# Both identities of the app can resolve Key Vault references:
# the user-assigned identity (workload) and the system-assigned one (Key Vault reference resolution).
resource "azurerm_role_assignment" "kv_secrets_user_uami" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

resource "azurerm_role_assignment" "kv_secrets_user_system" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_function_app_flex_consumption.this.identity[0].principal_id
}

resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "diag-to-central-law"
  target_resource_id         = azurerm_key_vault.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category_group = "audit"
  }
}
