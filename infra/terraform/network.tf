# Private endpoints in the spoke, registered in the hub private DNS zones.
locals {
  private_endpoints = {
    blob = {
      resource_id = azurerm_storage_account.this.id
      subresource = "blob"
      dns_zone_id = var.private_dns_zone_ids.blob
    }
    queue = {
      resource_id = azurerm_storage_account.this.id
      subresource = "queue"
      dns_zone_id = var.private_dns_zone_ids.queue
    }
    vault = {
      resource_id = azurerm_key_vault.this.id
      subresource = "vault"
      dns_zone_id = var.private_dns_zone_ids.vault
    }
    # Private path for deployments from a self-hosted runner in the VNet.
    sites = {
      resource_id = azurerm_function_app_flex_consumption.this.id
      subresource = "sites"
      dns_zone_id = var.private_dns_zone_ids.sites
    }
  }
}

resource "azurerm_private_endpoint" "this" {
  for_each = local.private_endpoints

  name                = "${local.names.private_endpoint}-${each.key}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  subnet_id           = var.private_endpoint_subnet_id

  private_service_connection {
    name                           = "psc-${each.key}"
    private_connection_resource_id = each.value.resource_id
    subresource_names              = [each.value.subresource]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [each.value.dns_zone_id]
  }

  tags = local.tags
}
