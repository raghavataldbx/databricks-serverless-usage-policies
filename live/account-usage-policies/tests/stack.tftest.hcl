# Offline tests for the stack guards. No credentials, no API calls.
#   terraform -chdir=live/account-usage-policies init
#   terraform -chdir=live/account-usage-policies test
mock_provider "databricks" {
  alias = "account"
  mock_resource "databricks_budget_policy" {
    defaults = { policy_id = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee" }
  }
}

variables {
  account_id        = "00000000-0000-0000-0000-000000000000"
  required_tag_keys = ["CostCenter"]
  teams = {
    orders = {
      workspace_ids = [1111111111111111]
      tags          = [{ key = "CostCenter", value = "3001" }]
      user_groups   = ["grp-orders-engineers"]
    }
    billing = {
      apply_to_all_workspaces = true
      tags                    = [{ key = "CostCenter", value = "1002" }]
      user_groups             = ["grp-billing-analysts"]
    }
  }
}

run "stack_plans_and_names_policies_by_prefix" {
  command = apply
  assert {
    condition     = output.policy_names["orders"] == "usage-orders" && output.policy_names["billing"] == "usage-billing"
    error_message = "default names must be <name_prefix>-<team>"
  }
  assert {
    condition     = length(output.rule_set_names) == 2
    error_message = "one rule set per team expected"
  }
}

run "policy_name_override_and_prefix" {
  command = apply
  variables {
    name_prefix = "fin"
    teams = {
      orders = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "3001" }]
        user_groups   = ["grp-orders-engineers"]
        policy_name   = "fin-orders-shared"
      }
      billing = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "1002" }]
        user_groups   = ["grp-billing-analysts"]
      }
    }
  }
  assert {
    condition     = output.policy_names["orders"] == "fin-orders-shared" && output.policy_names["billing"] == "fin-billing"
    error_message = "policy_name override and name_prefix not applied"
  }
}

run "same_principal_on_two_policies_fails" {
  command = plan
  variables {
    teams = {
      orders = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "3001" }]
        user_groups   = ["grp-shared"]
      }
      billing = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "1002" }]
        user_groups   = ["grp-shared"]
      }
    }
  }
  expect_failures = [terraform_data.guard]
}

run "same_user_email_on_two_policies_fails" {
  command = plan
  variables {
    teams = {
      orders = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "3001" }]
        users         = ["jane.doe@example.com"]
      }
      billing = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "1002" }]
        users         = ["jane.doe@example.com"]
      }
    }
  }
  expect_failures = [terraform_data.guard]
}

run "same_principal_allowed_by_explicit_opt_out" {
  command = apply
  variables {
    allow_multiple_policies = ["groups/grp-shared"]
    teams = {
      orders = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "3001" }]
        user_groups   = ["grp-shared"]
      }
      billing = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "1002" }]
        user_groups   = ["grp-shared"]
      }
    }
  }
  assert {
    condition     = length(output.policy_names) == 2
    error_message = "opt-out should allow the stack to plan"
  }
}

run "manager_grant_does_not_count_as_user" {
  command = apply
  variables {
    teams = {
      orders = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "3001" }]
        user_groups   = ["grp-orders-engineers"]
      }
      billing = {
        workspace_ids  = [1111111111111111]
        tags           = [{ key = "CostCenter", value = "1002" }]
        user_groups    = ["grp-billing-analysts"]
        manager_groups = ["grp-orders-engineers"]
      }
    }
  }
  assert {
    condition     = length(output.policy_ids) == 2
    error_message = "a manager-only grant should not trip the one-policy guard"
  }
}

run "duplicate_policy_names_fail" {
  command = plan
  variables {
    teams = {
      orders = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "3001" }]
        user_groups   = ["grp-orders-engineers"]
        policy_name   = "usage-shared"
      }
      billing = {
        workspace_ids = [1111111111111111]
        tags          = [{ key = "CostCenter", value = "1002" }]
        user_groups   = ["grp-billing-analysts"]
        policy_name   = "usage-shared"
      }
    }
  }
  expect_failures = [terraform_data.guard]
}

run "empty_teams_fails" {
  command = plan
  variables {
    teams = {}
  }
  expect_failures = [var.teams]
}

run "invalid_allow_entry_fails" {
  command = plan
  variables {
    allow_multiple_policies = ["grp-shared"]
  }
  expect_failures = [var.allow_multiple_policies]
}

run "invalid_account_id_fails" {
  command = plan
  variables {
    account_id = "not-a-uuid"
  }
  expect_failures = [var.account_id]
}

run "invalid_name_prefix_fails" {
  command = plan
  variables {
    name_prefix = "Usage_"
  }
  expect_failures = [var.name_prefix]
}
