# Offline tests. No credentials, no API calls.
#   terraform -chdir=modules/usage-policy init
#   terraform -chdir=modules/usage-policy test
mock_provider "databricks" {
  mock_resource "databricks_budget_policy" {
    defaults = { policy_id = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee" }
  }
}

variables {
  account_id         = "00000000-0000-0000-0000-000000000000"
  name               = "usage-orders"
  workspace_ids      = [1111111111111111]
  tags               = [{ key = "Team", value = "orders" }, { key = "CostCenter", value = "3001" }]
  user_groups        = ["grp-orders-engineers"]
  service_principals = ["11111111-2222-3333-4444-555555555555"]
  manager_groups     = ["grp-finops"]
}

run "happy_path_builds_policy_and_rule_set" {
  command = apply

  assert {
    condition     = databricks_budget_policy.this.policy_name == "usage-orders"
    error_message = "policy name not passed through"
  }
  assert {
    condition     = databricks_access_control_rule_set.this.name == "accounts/00000000-0000-0000-0000-000000000000/budgetPolicies/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee/ruleSets/default"
    error_message = "rule set name must be accounts/<id>/budgetPolicies/<policy_id>/ruleSets/default"
  }
  assert {
    condition     = output.rule_set_name == databricks_access_control_rule_set.this.name
    error_message = "rule_set_name output wrong"
  }
  assert {
    condition     = output.policy_id == "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
    error_message = "policy_id output wrong"
  }
  assert {
    condition     = contains([for r in databricks_access_control_rule_set.this.grant_rules : r.role], "roles/budgetPolicy.user") && contains([for r in databricks_access_control_rule_set.this.grant_rules : r.role], "roles/budgetPolicy.manager")
    error_message = "both user and manager roles should be granted"
  }
}

run "all_workspaces_requires_explicit_flag" {
  command = plan
  variables {
    workspace_ids           = []
    apply_to_all_workspaces = true
  }
  assert {
    condition     = length(databricks_budget_policy.this.binding_workspace_ids) == 0
    error_message = "empty binding expected when apply_to_all_workspaces is true"
  }
}

run "empty_workspace_ids_without_flag_fails" {
  command = plan
  variables {
    workspace_ids = []
  }
  expect_failures = [databricks_budget_policy.this]
}

run "workspace_ids_and_all_workspaces_conflict" {
  command = plan
  variables {
    apply_to_all_workspaces = true
  }
  expect_failures = [databricks_budget_policy.this]
}

run "no_tags_fails" {
  command = plan
  variables {
    tags = []
  }
  expect_failures = [var.tags]
}

run "empty_tag_key_fails" {
  command = plan
  variables {
    tags = [{ key = " ", value = "orders" }]
  }
  expect_failures = [var.tags]
}

run "empty_tag_value_fails" {
  command = plan
  variables {
    tags = [{ key = "Team", value = "" }]
  }
  expect_failures = [var.tags]
}

run "duplicate_tag_key_fails" {
  command = plan
  variables {
    tags = [{ key = "Team", value = "orders" }, { key = "team", value = "billing" }]
  }
  expect_failures = [var.tags]
}

run "reserved_tag_key_fails" {
  command = plan
  variables {
    tags = [{ key = "budget-policy-id", value = "x" }]
  }
  expect_failures = [var.tags]
}

run "required_tag_missing_fails" {
  command = plan
  variables {
    required_tag_keys = ["CostCenter", "Environment"]
  }
  expect_failures = [databricks_budget_policy.this]
}

run "required_tags_present_passes" {
  command = plan
  variables {
    required_tag_keys = ["CostCenter"]
  }
  assert {
    condition     = databricks_budget_policy.this.policy_name == "usage-orders"
    error_message = "should plan when required tags are present"
  }
}

run "no_user_grantee_fails" {
  command = plan
  variables {
    user_groups        = []
    service_principals = []
    users              = []
  }
  expect_failures = [databricks_access_control_rule_set.this]
}

run "manager_only_is_not_enough" {
  command = plan
  variables {
    user_groups        = []
    service_principals = []
    manager_groups     = ["grp-finops"]
  }
  expect_failures = [databricks_access_control_rule_set.this]
}

run "bad_user_email_fails" {
  command = plan
  variables {
    users = ["users/jane.doe@example.com"]
  }
  expect_failures = [var.users]
}

run "bad_service_principal_id_fails" {
  command = plan
  variables {
    service_principals = ["orders-etl-sp"]
  }
  expect_failures = [var.service_principals]
}

run "empty_group_name_fails" {
  command = plan
  variables {
    user_groups = [""]
  }
  expect_failures = [var.user_groups]
}

run "group_with_prefix_fails" {
  command = plan
  variables {
    user_groups = ["groups/grp-orders-engineers"]
  }
  expect_failures = [var.user_groups]
}

run "bad_policy_name_fails" {
  command = plan
  variables {
    name = "Usage Orders!"
  }
  expect_failures = [var.name]
}

run "non_positive_workspace_id_fails" {
  command = plan
  variables {
    workspace_ids = [0]
  }
  expect_failures = [var.workspace_ids]
}

run "bad_account_id_fails" {
  command = plan
  variables {
    account_id = "not-a-uuid"
  }
  expect_failures = [var.account_id]
}
