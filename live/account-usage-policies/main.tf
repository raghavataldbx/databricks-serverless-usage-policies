locals {
  # Final policy name per team.
  policy_names = { for k, t in var.teams : k => coalesce(t.policy_name, "${var.name_prefix}-${k}") }

  duplicate_policy_names = distinct([
    for n in values(local.policy_names) : n
    if length([for m in values(local.policy_names) : m if m == n]) > 1
  ])

  # User-role principals per team, in rule-set format.
  user_principals = {
    for k, t in var.teams : k => concat(
      [for g in t.user_groups : "groups/${g}"],
      [for u in t.users : "users/${u}"],
      [for s in t.service_principals : "servicePrincipals/${s}"],
    )
  }

  # principal -> policy names where it holds the User role.
  principal_policies = {
    for p in distinct(flatten(values(local.user_principals))) : p => [
      for k, ps in local.user_principals : local.policy_names[k] if contains(ps, p)
    ]
  }

  # Principals on more than one policy that were not explicitly allowed.
  multi_policy_violations = [
    for p, names in local.principal_policies : "${p} -> [${join(", ", names)}]"
    if length(names) > 1 && !contains(var.allow_multiple_policies, p)
  ]
}

module "policy" {
  source   = "../../modules/usage-policy"
  for_each = var.teams

  providers = {
    databricks = databricks.account
  }

  account_id              = var.account_id
  name                    = local.policy_names[each.key]
  workspace_ids           = each.value.workspace_ids
  apply_to_all_workspaces = each.value.apply_to_all_workspaces
  tags                    = each.value.tags
  required_tag_keys       = var.required_tag_keys
  user_groups             = each.value.user_groups
  users                   = each.value.users
  service_principals      = each.value.service_principals
  manager_groups          = each.value.manager_groups
  manager_users           = each.value.manager_users
}

# Stack-wide guards. A terraform_data resource has no provider and no API calls;
# it exists only so the preconditions run at plan time and fail the plan.
resource "terraform_data" "guard" {
  lifecycle {
    precondition {
      condition     = length(local.duplicate_policy_names) == 0
      error_message = "Duplicate usage policy names: ${join(", ", local.duplicate_policy_names)}. Set a unique policy_name on one of the teams."
    }
    precondition {
      condition     = length(local.multi_policy_violations) == 0
      error_message = "Principal(s) granted User on more than one usage policy. Usage would be attributed to the alphabetically-first policy, which is a wrong-attribution risk. Fix the grants, or list the principal in allow_multiple_policies if this is intended. Violations: ${join("; ", local.multi_policy_violations)}"
    }
  }
}
