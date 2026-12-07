# Example values only. Replace every value before use.
#
# One Databricks ACCOUNT per tfvars file and per state. A second account gets its own
# envs/<account>.tfvars and its own backend key. Never point two accounts at one state.
#
# Run from live/account-usage-policies:
#   terraform test
#   terraform plan  -var-file=envs/example.tfvars
#   terraform apply -var-file=envs/example.tfvars

account_id = "00000000-0000-0000-0000-000000000000"

# Azure accounts: https://accounts.azuredatabricks.net  GCP: https://accounts.gcp.databricks.com
account_host = "https://accounts.cloud.databricks.com"

name_prefix       = "usage"
required_tag_keys = ["CostCenter"]

# Intentional exceptions to the one-policy rule (empty by default).
allow_multiple_policies = []

teams = {
  # Pinned to two workspaces. Usage is tagged for orders.
  orders = {
    workspace_ids = [1111111111111111, 2222222222222222]
    tags = [
      { key = "Team", value = "orders" },
      { key = "CostCenter", value = "3001" },
    ]
    user_groups        = ["grp-orders-engineers"]
    service_principals = ["11111111-2222-3333-4444-555555555555"] # orders ETL run-as SP
    manager_groups     = ["grp-finops"]                           # can edit policy + grants
  }

  # Individual user grant mixed with a group.
  billing = {
    apply_to_all_workspaces = true # explicit: bound to every workspace in the account
    tags = [
      { key = "Team", value = "billing" },
      { key = "CostCenter", value = "1002" },
    ]
    user_groups = ["grp-billing-analysts"]
    users       = ["jane.doe@example.com"]
  }

  # Custom policy name instead of the prefix convention.
  data-platform = {
    workspace_ids = [1111111111111111]
    policy_name   = "usage-data-platform-shared"
    tags = [
      { key = "Team", value = "data-platform" },
      { key = "CostCenter", value = "2004" },
    ]
    user_groups = ["grp-data-platform"]
  }
}
