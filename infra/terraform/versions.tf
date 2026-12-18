terraform {
  # Client A standard: Terraform >= 1.5, azurerm pinned with ~>.
  required_version = ">= 1.5"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.30" # azurerm_function_app_flex_consumption + ARM-path storage containers
    }
  }

  # Remote state in the platform subscription, one state per app per environment.
  # Values come from environments/<env>.backend.hcl (set by the platform team):
  #   terraform init -backend-config=environments/<env>.backend.hcl
  backend "azurerm" {}
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy = false
    }
  }

  subscription_id = var.subscription_id # one subscription per environment; never a literal here

  # Storage account has shared-key auth disabled: use Entra ID for data-plane calls.
  storage_use_azuread = true
}
