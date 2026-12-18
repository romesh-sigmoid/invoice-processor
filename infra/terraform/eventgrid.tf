# EventGrid-sourced blob trigger (process_invoice): BlobCreated in invoices-incoming -> blobs extension webhook.
# Two-phase: apply with enable_blob_event_subscription = false, deploy the code, then apply again with true
# (Event Grid validates the webhook, which needs the function running).
resource "azurerm_eventgrid_system_topic" "storage" {
  name                   = local.names.eventgrid_topic
  resource_group_name    = azurerm_resource_group.this.name
  location               = azurerm_resource_group.this.location
  source_arm_resource_id = azurerm_storage_account.this.id
  topic_type             = "Microsoft.Storage.StorageAccounts"
  tags                   = local.tags
}

data "azurerm_function_app_host_keys" "this" {
  count = var.enable_blob_event_subscription ? 1 : 0

  name                = azurerm_function_app_flex_consumption.this.name
  resource_group_name = azurerm_resource_group.this.name
}

resource "azurerm_eventgrid_system_topic_event_subscription" "incoming" {
  count = var.enable_blob_event_subscription ? 1 : 0

  name                = local.names.eventgrid_sub
  system_topic        = azurerm_eventgrid_system_topic.storage.name
  resource_group_name = azurerm_resource_group.this.name

  included_event_types = ["Microsoft.Storage.BlobCreated"]

  subject_filter {
    subject_begins_with = "/blobServices/default/containers/${local.incoming_container}/"
  }

  # The blobs extension key ends up in Terraform state: state must stay in the access-controlled platform backend.
  webhook_endpoint {
    url = "https://${azurerm_function_app_flex_consumption.this.default_hostname}/runtime/webhooks/blobs?functionName=Host.Functions.process_invoice&code=${data.azurerm_function_app_host_keys.this[0].blobs_extension_key}"
  }

  retry_policy {
    max_delivery_attempts = 30
    event_time_to_live    = 1440
  }
}
