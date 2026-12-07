# One serverless usage policy and its access-control rule set.
# The caller passes an account-level provider:
#   providers = { databricks = databricks.account }

locals {
  tag_keys        = [for t in var.tags : t.key]
  has_user_grants = length(var.user_groups) + length(var.users) + length(var.service_principals) > 0
  has_manager     = length(var.manager_groups) + length(var.manager_users) > 0
}

resource "databricks_budget_policy" "this" {
  policy_name           = var.name
  binding_workspace_ids = var.workspace_ids
  custom_tags           = var.tags

  lifecycle {
    precondition {
      condition     = length(var.workspace_ids) > 0 || var.apply_to_all_workspaces
      error_message = "Policy ${var.name} has no workspace_ids. An empty binding applies it to EVERY workspace in the account. Set apply_to_all_workspaces = true to confirm that is intended."
    }
    precondition {
      condition     = !(length(var.workspace_ids) > 0 && var.apply_to_all_workspaces)
      error_message = "Policy ${var.name} sets both workspace_ids and apply_to_all_workspaces = true. Choose one."
    }
    precondition {
      condition     = alltrue([for k in var.required_tag_keys : contains(local.tag_keys, k)])
      error_message = "Policy ${var.name} is missing required tag key(s): ${join(", ", [for k in var.required_tag_keys : k if !contains(local.tag_keys, k)])}."
    }
  }
}

resource "databricks_access_control_rule_set" "this" {
  # Authoritative: this replaces every grant on the policy.
  name = "accounts/${var.account_id}/budgetPolicies/${databricks_budget_policy.this.policy_id}/ruleSets/default"

  grant_rules {
    role = "roles/budgetPolicy.user"
    principals = concat(
      [for g in var.user_groups : "groups/${g}"],
      [for u in var.users : "users/${u}"],
      [for s in var.service_principals : "servicePrincipals/${s}"],
    )
  }

  dynamic "grant_rules" {
    for_each = local.has_manager ? [1] : []
    content {
      role = "roles/budgetPolicy.manager"
      principals = concat(
        [for g in var.manager_groups : "groups/${g}"],
        [for u in var.manager_users : "users/${u}"],
      )
    }
  }

  lifecycle {
    precondition {
      condition     = local.has_user_grants
      error_message = "Policy ${var.name} has no User grantee. Add at least one of user_groups, users or service_principals, or the policy applies to nobody."
    }
  }
}
