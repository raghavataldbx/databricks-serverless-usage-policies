output "policy_id" {
  description = "Databricks usage policy ID (use as usage_policy_id / budget_policy_id on jobs and pipelines)."
  value       = databricks_budget_policy.this.policy_id
}

output "name" {
  description = "Policy name."
  value       = databricks_budget_policy.this.policy_name
}

output "rule_set_name" {
  description = "Name of the access-control rule set that grants access to the policy."
  value       = databricks_access_control_rule_set.this.name
}
