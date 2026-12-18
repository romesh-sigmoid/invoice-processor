resource "azurerm_resource_group" "this" {
  name     = local.names.resource_group
  location = var.location
  tags     = local.tags
}

# Workload identity: storage (host + bindings), Key Vault secrets, App Insights ingestion.
resource "azurerm_user_assigned_identity" "app" {
  name                = local.names.identity
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
}

# Workspace-based Application Insights on the central Log Analytics workspace; Entra auth only.
resource "azurerm_application_insights" "this" {
  name                          = local.names.app_insights
  location                      = azurerm_resource_group.this.location
  resource_group_name           = azurerm_resource_group.this.name
  workspace_id                  = var.log_analytics_workspace_id
  application_type              = "other"
  local_authentication_disabled = true
  tags                          = local.tags
}

resource "azurerm_role_assignment" "appi_publisher" {
  scope                = azurerm_application_insights.this.id
  role_definition_name = "Monitoring Metrics Publisher"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}
