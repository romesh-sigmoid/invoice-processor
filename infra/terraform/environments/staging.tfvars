# staging — values marked <...> are provided by the platform team. No secrets in this file.
environment = "staging"
location    = "westeurope"
app_name    = "invproc"

subscription_id = "<staging subscription id>"

owner               = "<team alias>"
cost_center         = "<cost center code>"
data_classification = "confidential"

log_analytics_workspace_id = "<central Log Analytics workspace resource id>"
integration_subnet_id      = "<spoke subnet id delegated to Microsoft.App/environments>"
private_endpoint_subnet_id = "<spoke private endpoint subnet id>"
private_dns_zone_ids = {
  blob  = "<hub privatelink.blob.core.windows.net zone id>"
  queue = "<hub privatelink.queue.core.windows.net zone id>"
  vault = "<hub privatelink.vaultcore.azure.net zone id>"
  sites = "<hub privatelink.azurewebsites.net zone id>"
}

approval_threshold = "5000"
approved_vendors   = "<comma-separated approved vendors>"

maximum_instance_count     = 10
instance_memory_in_mb      = 2048
key_vault_purge_protection = true

# Phase 2: set true after the first code deploy (Event Grid webhook handshake).
enable_blob_event_subscription = false

# Empty = deploy only through the private endpoint (self-hosted runner in the spoke).
scm_allowed_cidrs = []
