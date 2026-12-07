output "policy_ids" {
  description = "Team key -> usage policy ID. Feed these into job / pipeline budget_policy_id settings."
  value       = { for k, m in module.policy : k => m.policy_id }
}

output "policy_names" {
  description = "Team key -> usage policy name."
  value       = { for k, m in module.policy : k => m.name }
}

output "rule_set_names" {
  description = "Team key -> access-control rule set name."
  value       = { for k, m in module.policy : k => m.rule_set_name }
}
