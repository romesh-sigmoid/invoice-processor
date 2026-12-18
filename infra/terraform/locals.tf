locals {
  # Client A naming: {type}-cla-{app}-{env}-{region}; storage/ACR have no dashes.
  env_codes    = { staging = "stg" }
  region_codes = { westeurope = "weu", northeurope = "neu" }

  env    = lookup(local.env_codes, var.environment, var.environment)
  region = local.region_codes[var.location]
  suffix = "cla-${var.app_name}-${local.env}-${local.region}"

  names = {
    resource_group   = "rg-${local.suffix}"
    identity         = "id-${local.suffix}"
    storage          = "stcla${var.app_name}${local.env}${local.region}" # <= 24, lowercase alnum
    key_vault        = "kv-${local.suffix}"                              # <= 24
    plan             = "asp-${local.suffix}"
    function_app     = "func-${local.suffix}"
    app_insights     = "appi-${local.suffix}"
    eventgrid_topic  = "evgt-${local.suffix}"
    eventgrid_sub    = "evgs-incoming-${local.suffix}"
    private_endpoint = "pe-${local.suffix}"
  }

  # Containers used by the app + the Flex deployment package container.
  incoming_container   = "invoices-incoming"
  processed_container  = "invoices-processed"
  deployment_container = "deploymentpackage"

  tags = {
    owner               = var.owner
    cost-center         = var.cost_center
    environment         = var.environment
    app                 = "invoice-processor"
    data-classification = var.data_classification
  }
}
