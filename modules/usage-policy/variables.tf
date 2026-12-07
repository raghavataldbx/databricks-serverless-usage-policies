variable "account_id" {
  description = "Databricks account ID. Used to build the rule set name."
  type        = string
  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.account_id))
    error_message = "account_id must be a UUID."
  }
}

variable "name" {
  description = "Usage policy name, for example usage-orders. Must be unique within the account."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]{1,62}$", var.name))
    error_message = "name must be 2-63 characters: lowercase letters, digits, '-' or '_', starting with a letter or digit."
  }
}

variable "workspace_ids" {
  description = "Workspaces the policy is bound to. Leave empty only together with apply_to_all_workspaces = true."
  type        = list(number)
  default     = []
  validation {
    condition     = alltrue([for w in var.workspace_ids : w > 0 && floor(w) == w])
    error_message = "workspace_ids must be positive integers."
  }
  validation {
    condition     = length(distinct(var.workspace_ids)) == length(var.workspace_ids)
    error_message = "workspace_ids must not contain duplicates."
  }
}

variable "apply_to_all_workspaces" {
  description = "Must be true when workspace_ids is empty. An empty binding applies the policy to every workspace in the account."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Fixed attribution tags written to system.billing.usage.custom_tags. At least one is required."
  type = list(object({
    key   = string
    value = string
  }))
  validation {
    condition     = length(var.tags) >= 1
    error_message = "At least one tag is required."
  }
  validation {
    condition     = alltrue([for t in var.tags : length(trimspace(t.key)) > 0])
    error_message = "Tag keys must be non-empty."
  }
  validation {
    condition     = alltrue([for t in var.tags : length(trimspace(t.value)) > 0])
    error_message = "Tag values must be non-empty."
  }
  validation {
    condition     = length(distinct([for t in var.tags : lower(t.key)])) == length(var.tags)
    error_message = "Tag keys must be unique within a policy (compared case-insensitively)."
  }
  validation {
    condition     = !contains([for t in var.tags : lower(t.key)], "budget-policy-name") && !contains([for t in var.tags : lower(t.key)], "budget-policy-id") && !contains([for t in var.tags : lower(t.key)], "budget-policy-resolution-result")
    error_message = "budget-policy-name, budget-policy-id and budget-policy-resolution-result are reserved tag keys."
  }
}

variable "required_tag_keys" {
  description = "Tag keys every policy in the stack must carry, for example [\"CostCenter\"]."
  type        = list(string)
  default     = []
}

variable "user_groups" {
  description = "Account group display names granted roles/budgetPolicy.user."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for g in var.user_groups : length(trimspace(g)) > 0 && !startswith(g, "groups/")])
    error_message = "user_groups must be plain account group display names (no empty values, no 'groups/' prefix)."
  }
}

variable "users" {
  description = "User emails granted roles/budgetPolicy.user."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for u in var.users : can(regex("^[^@\\s/]+@[^@\\s/]+\\.[^@\\s/]+$", u))])
    error_message = "users must be email addresses (no 'users/' prefix)."
  }
}

variable "service_principals" {
  description = "Service principal application IDs (UUIDs) granted roles/budgetPolicy.user."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for s in var.service_principals : can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", s))])
    error_message = "service_principals must be application ID UUIDs (no 'servicePrincipals/' prefix)."
  }
}

variable "manager_groups" {
  description = "Account group display names granted roles/budgetPolicy.manager (can edit the policy and its permissions)."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for g in var.manager_groups : length(trimspace(g)) > 0 && !startswith(g, "groups/")])
    error_message = "manager_groups must be plain account group display names (no empty values, no 'groups/' prefix)."
  }
}

variable "manager_users" {
  description = "User emails granted roles/budgetPolicy.manager."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for u in var.manager_users : can(regex("^[^@\\s/]+@[^@\\s/]+\\.[^@\\s/]+$", u))])
    error_message = "manager_users must be email addresses (no 'users/' prefix)."
  }
}
