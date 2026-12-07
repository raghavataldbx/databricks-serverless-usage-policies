variable "account_id" {
  description = "Databricks account ID (from the account console)."
  type        = string
  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.account_id))
    error_message = "account_id must be a UUID."
  }
}

variable "account_host" {
  description = "Account console URL for your cloud. Default is AWS; use the Azure or GCP account host if your account runs there."
  type        = string
  default     = "https://accounts.cloud.databricks.com"
}

variable "name_prefix" {
  description = "Prefix for generated policy names: <name_prefix>-<team key>, unless a team sets policy_name."
  type        = string
  default     = "usage"
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}$", var.name_prefix))
    error_message = "name_prefix must be 2-31 characters: lowercase letters, digits and '-'."
  }
}

variable "required_tag_keys" {
  description = "Tag keys every policy must carry, for example [\"CostCenter\"]. Enforced by the module."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for k in var.required_tag_keys : length(trimspace(k)) > 0])
    error_message = "required_tag_keys must not contain empty strings."
  }
}

variable "allow_multiple_policies" {
  description = "Principals that are intentionally granted User on more than one policy. Format: groups/<name>, users/<email> or servicePrincipals/<uuid>. Their usage is attributed to the alphabetically-first policy, so only list them on purpose."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for p in var.allow_multiple_policies : can(regex("^(groups/[^/]+|users/[^/@\\s]+@[^/@\\s]+|servicePrincipals/[0-9a-fA-F-]{36})$", p))])
    error_message = "allow_multiple_policies entries must look like groups/<name>, users/<email> or servicePrincipals/<uuid>."
  }
}

variable "teams" {
  description = "One usage policy per team, keyed by team name. Each user should be granted exactly ONE policy."
  type = map(object({
    workspace_ids           = optional(list(number), [])
    apply_to_all_workspaces = optional(bool, false)
    tags                    = list(object({ key = string, value = string }))
    user_groups             = optional(list(string), [])
    users                   = optional(list(string), [])
    service_principals      = optional(list(string), [])
    manager_groups          = optional(list(string), [])
    manager_users           = optional(list(string), [])
    policy_name             = optional(string)
  }))
  validation {
    condition     = length(var.teams) > 0
    error_message = "Define at least one team."
  }
}
