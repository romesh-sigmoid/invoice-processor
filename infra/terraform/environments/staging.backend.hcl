# staging remote state — set by the platform team (platform subscription, one state per app per environment).
resource_group_name  = "<platform state resource group>"
storage_account_name = "<platform state storage account>"
container_name       = "tfstate"
key                  = "invoice-processor/staging.tfstate"
use_azuread_auth     = true
