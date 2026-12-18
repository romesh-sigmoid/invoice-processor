# ---------------------------------------------------------------------------
# Environment / placement
# ---------------------------------------------------------------------------
variable "subscription_id" {
  description = "Target subscription for this environment (one subscription per environment)."
  type        = string
}

variable "environment" {
  description = "Environment name."
  type        = string
  validation {
    condition     = contains(["dev", "qa", "staging", "prod"], var.environment)
    error_message = "environment must be one of dev, qa, staging, prod (client-a environments)."
  }
}

variable "location" {
  description = "Azure region. Client A approves westeurope (primary) and northeurope (DR)."
  type        = string
  default     = "westeurope"
  validation {
    condition     = contains(["westeurope", "northeurope"], var.location)
    error_message = "location must be an approved client-a region: westeurope or northeurope."
  }
}

variable "app_name" {
  description = "Short app code used in resource names (<= 8 chars so Key Vault/storage names fit 24 chars)."
  type        = string
  default     = "invproc"
  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.app_name))
    error_message = "app_name must be 2-8 lowercase letters/digits."
  }
}

# ---------------------------------------------------------------------------
# Required client-a tags
# ---------------------------------------------------------------------------
variable "owner" {
  description = "Team alias that owns the workload (tag: owner)."
  type        = string
}

variable "cost_center" {
  description = "Cost center code (tag: cost-center)."
  type        = string
}

variable "data_classification" {
  description = "Data classification (tag: data-classification)."
  type        = string
  default     = "confidential" # invoices: financial data
  validation {
    condition     = contains(["public", "internal", "confidential"], var.data_classification)
    error_message = "data_classification must be public, internal or confidential."
  }
}

# ---------------------------------------------------------------------------
# Platform-provided resources (created by the platform team, referenced here)
# ---------------------------------------------------------------------------
variable "log_analytics_workspace_id" {
  description = "Resource ID of the central Log Analytics workspace."
  type        = string
}

variable "integration_subnet_id" {
  description = "Spoke subnet for Flex Consumption VNet integration (delegated to Microsoft.App/environments, /27 or larger)."
  type        = string
}

variable "private_endpoint_subnet_id" {
  description = "Spoke subnet for private endpoints."
  type        = string
}

variable "private_dns_zone_ids" {
  description = "Hub private DNS zone IDs for privatelink.blob/queue.core.windows.net, privatelink.vaultcore.azure.net and privatelink.azurewebsites.net."
  type = object({
    blob  = string
    queue = string
    vault = string
    sites = string
  })
}

# ---------------------------------------------------------------------------
# Application settings (non-secret)
# ---------------------------------------------------------------------------
variable "approval_threshold" {
  description = "Invoice total above which human approval is needed (APPROVAL_THRESHOLD)."
  type        = string
  default     = "5000"
}

variable "approved_vendors" {
  description = "Comma-separated list of approved vendors (APPROVED_VENDORS)."
  type        = string
  default     = ""
}

variable "approval_webhook_secret_name" {
  description = "Key Vault secret NAME holding APPROVAL_WEBHOOK_URL (value is set out of band, never in Terraform)."
  type        = string
  default     = "APPROVAL-WEBHOOK-URL"
}

# ---------------------------------------------------------------------------
# Function app sizing and access
# ---------------------------------------------------------------------------
variable "maximum_instance_count" {
  description = "Flex Consumption maximum scale-out instance count."
  type        = number
  default     = 40
}

variable "instance_memory_in_mb" {
  description = "Flex Consumption instance memory (512, 2048 or 4096)."
  type        = number
  default     = 2048
}

variable "enable_blob_event_subscription" {
  description = "Create the Event Grid subscription for the EventGrid blob trigger. Set true only AFTER the first code deploy (the webhook handshake needs the function code running)."
  type        = bool
  default     = false
}

variable "scm_allowed_cidrs" {
  description = "Public CIDRs allowed to reach the deployment (SCM) endpoint. Empty = deny public; deploy from a self-hosted runner through the sites private endpoint."
  type        = list(string)
  default     = []
}

variable "key_vault_purge_protection" {
  description = "Enable Key Vault purge protection (recommended for staging/prod)."
  type        = bool
  default     = true
}
