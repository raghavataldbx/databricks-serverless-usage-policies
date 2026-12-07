terraform {
  required_version = ">= 1.9, < 2.0"
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = ">= 1.121, < 2.0"
    }
  }
  # One state per Databricks ACCOUNT. Example (adapt names):
  # backend "s3" {
  #   bucket = "<your-tfstate-bucket>"
  #   key    = "accounts/<account-name>/usage-policies.tfstate"
  #   region = "us-east-1"
  # }
}

# Account-level provider. Authenticate as an account admin (or billing admin) service
# principal with OAuth M2M: DATABRICKS_CLIENT_ID / DATABRICKS_CLIENT_SECRET. No PATs.
# There is no workspace-level API for usage policies.
provider "databricks" {
  alias      = "account"
  host       = var.account_host
  account_id = var.account_id
}
