# Serverless usage policies (Terraform)

Terraform for Databricks **serverless usage policies** (formerly *budget policies*). A policy is a set of fixed tags that is written to `system.billing.usage` for serverless usage by the principals allowed to use it. This repo creates the policies at the **account** level and manages who may use them.

Status: `terraform fmt`, `terraform validate` and the offline mock-provider tests pass. Nothing here has been applied to a Databricks account. Usage policies are in Public Preview.

```
modules/usage-policy/        one policy + its access-control rule set (generic, no environment values)
  tests/module.tftest.hcl    guardrail tests, mock provider
live/account-usage-policies/ root stack: account provider, one module per team, cross-team guards
  envs/example.tfvars        example teams (placeholder IDs and names)
  tests/stack.tftest.hcl     stack-level tests (one-policy guard, naming, opt-out), mock provider
```

## What it creates, and what it does not

**Creates:** one `databricks_budget_policy` per team (name, workspace binding, fixed tags) and one `databricks_access_control_rule_set` per policy (who can use it, who can manage it).

**Does not:**
- grant compute access. Users still need `CAN_USE` on the workspace's serverless compute (Default Interactive / Automated Compute), or they get `ENTITLEMENT_DENIED`.
- create compute objects (serverless compute is not a Terraform resource here).
- set budgets or alerts.
- configure jobs or pipelines. They reference a policy by ID (see *Pinning a policy on jobs and pipelines*).

## Prerequisites

- **Service principal** with the account admin or billing admin role, authenticated with OAuth M2M (`DATABRICKS_CLIENT_ID` / `DATABRICKS_CLIENT_SECRET`). Usage policies have no workspace-level API.
- **Account ID** (UUID) and the account console host for your cloud (AWS default: `https://accounts.cloud.databricks.com`; set `account_host` for Azure or GCP).
- **Account-level groups**, synced via SCIM or automatic identity management. Workspace-local groups cannot be granted. Principals are written as `groups/<display name>`, `users/<email>`, or `servicePrincipals/<application id>`.
- **One state per Databricks account.** Each account gets its own tfvars file and its own backend key. Never point two accounts at one state.

## Run

```bash
# Offline checks (no credentials)
terraform -chdir=modules/usage-policy init && terraform -chdir=modules/usage-policy test
cd live/account-usage-policies
terraform init
terraform test

# Against a real account (replace every placeholder in your own tfvars first)
export DATABRICKS_CLIENT_ID=...       # account admin / billing admin SP
export DATABRICKS_CLIENT_SECRET=...
terraform plan  -var-file=envs/example.tfvars -out=usage.tfplan
terraform apply usage.tfplan
terraform output policy_ids           # team -> policy ID
```

The stack fails the plan if any guard below trips, before anything is changed.

## Guardrails

| Guard | Where it is enforced | Test |
|---|---|---|
| A principal with `User` on more than one policy fails the plan, naming the principal and the policies. Opt out per principal with `allow_multiple_policies` | `terraform_data.guard` precondition (stack) | `same_principal_on_two_policies_fails`, `same_user_email_on_two_policies_fails`, `same_principal_allowed_by_explicit_opt_out` |
| At least one tag; keys and values non-empty; keys unique within a policy (case-insensitive); reserved `budget-policy-*` keys refused | Variable validation (module) | `no_tags_fails`, `empty_tag_key_fails`, `duplicate_tag_key_fails`, ... |
| `required_tag_keys` (for example `CostCenter`) must be present on every policy | Precondition on the policy (module) | `required_tag_keys` cases in module tests |
| At least one `User` grantee (group, user or SP). Manager-only is refused | Precondition on the rule set (module) | `no_user_grantee_fails`, `manager_only_is_not_enough` |
| Empty `workspace_ids` requires `apply_to_all_workspaces = true`. Both together are refused | Precondition on the policy (module) | `empty_workspace_ids_without_flag_fails`, `workspace_ids_and_all_workspaces_conflict` |
| Policy names unique across the stack (`<name_prefix>-<team>` unless `policy_name` is set) | Precondition on the stack guard | `duplicate_policy_names_fail` |
| Principal formats: emails for users, UUIDs for SP application IDs, non-empty group names without a `groups/` prefix | Variable validation (module and stack) | `bad_user_email_fails`, `bad_service_principal_id_fails`, `empty_group_name_fails`, `group_with_prefix_fails` |

**Known limit of the guard.** It compares principals as written. It cannot see group membership. A user who is in group A (on policy X) and group B (on policy Y) gets two policies, and the guard does not catch that. Keep the groups granted `User` on different policies disjoint, and check membership in the account console or with an account API before you apply.

## Behaviour (verified hands-on with a non-admin user on serverless interactive compute)

| Situation | What happens |
|---|---|
| Principal has exactly one usage policy | It is applied automatically. No user action. |
| Principal has two or more | The alphabetically-first policy is silently used. Wrong attribution risk. |
| Principal has no usage policy | Usage is allowed but untagged. |
| Policy granted but no `CAN_USE` on serverless compute | Denied with `ENTITLEMENT_DENIED`. A policy does not grant compute access. |
| Grant or revoke | Takes effect in about 1 minute. |

**Recommendation: grant each user exactly one policy.** The stack guard enforces this for direct grants.

Workspace admins and users with unrestricted cluster creation can see and choose all policies. The auto-apply rules are about non-admin users.

## Pinning a policy on jobs and pipelines

Use the policy ID from `terraform output policy_ids` (or read it from the job's own stack or variables):

```hcl
resource "databricks_job" "orders" {
  name             = "orders-nightly"
  budget_policy_id = "<policy-id-from-terraform-output-policy_ids>"
  # ...
}
```

The provider docs for `databricks_job` and `databricks_pipeline` (checked 2026-12) name the argument `budget_policy_id`. The brief for this repo also mentions `usage_policy_id`, but the docs checked do not list it. Confirm the name against the provider version you pin before you rely on it.

## Import existing objects

Use the policy ID (`policy_id`) and the rule set name, which contains that ID.

```bash
# Policy: import ID is the policy_id (from provider docs)
terraform import 'module.policy["orders"].databricks_budget_policy.this' <policy_id>

# Rule set: import ID is the full rule set name (inferred from the provider source, not
# tested here; the provider has no documented Import section for this resource)
terraform import 'module.policy["orders"].databricks_access_control_rule_set.this' \
  'accounts/<account_id>/budgetPolicies/<policy_id>/ruleSets/default'
```

Import both, then run `terraform plan`. Expect no changes. Importing the rule set brings in its current grants. Because the rule set is authoritative, the first plan shows the grants you have not written in the tfvars as removals. Review that before you apply.

## Query usage in `system.billing.usage`

Column names were checked against the [billing system table docs](https://docs.databricks.com/aws/en/admin/system-tables/billing). The `usage_metadata.budget_policy_id` field is deprecated; use `usage_metadata.usage_policy_id`. The serverless SKU filter (`sku_name LIKE '%SERVERLESS%'`) has not been checked against live data. Confirm it in your account.

Serverless DBUs with no policy (untagged):

```sql
SELECT usage_date,
       workspace_id,
       sku_name,
       billing_origin_product,
       SUM(usage_quantity) AS dbus
FROM system.billing.usage
WHERE usage_unit = 'DBU'
  AND sku_name LIKE '%SERVERLESS%'
  AND usage_metadata.usage_policy_id IS NULL
  AND usage_date >= date_sub(current_date(), 30)
GROUP BY ALL
ORDER BY dbus DESC;
```

Serverless DBUs by policy and tag:

```sql
SELECT usage_metadata.usage_policy_id AS usage_policy_id,
       custom_tags['Team']            AS team,
       custom_tags['CostCenter']      AS cost_center,
       SUM(usage_quantity)            AS dbus
FROM system.billing.usage
WHERE usage_unit = 'DBU'
  AND sku_name LIKE '%SERVERLESS%'
  AND usage_date >= date_sub(current_date(), 30)
GROUP BY ALL
ORDER BY dbus DESC;
```

## Important things to know

- **Rule sets are authoritative.** `databricks_access_control_rule_set` replaces every grant on the policy. Grants made in the UI or API are removed on the next apply. Manage all grants here.
- **Admins bypass the one-policy rule.** Workspace admins and unrestricted users can choose any policy, so the auto-apply behaviour only concerns non-admin users.
- **Manager grants are not counted.** The guard counts `User` grants only. Whether a `Manager` grant also gets usage applied was not verified, so do not assume either way.
- **Changes take about 1 minute** to reach serverless usage.
- **Public Preview.** Usage policies are in Public Preview. Check the release notes before you depend on them in production.
- **Policy names** use a conservative rule here (lowercase letters, digits, `-` and `_`, 2 to 63 characters). Loosen the regex in `modules/usage-policy/variables.tf` if your naming standard differs.
- **Tag keys** in `budget-policy-name`, `budget-policy-id` and `budget-policy-resolution-result` are reserved by the provider and refused here.
- **Limit of 20 tags** per policy, per the provider docs. This repo does not check the count.
- **Account host** must match your cloud (see `account_host`).

## Not verified in this repo

- The exact import ID for `databricks_access_control_rule_set` (inferred from the provider's default importer behaviour, not run against an account).
- The `usage_policy_id` argument name on jobs and pipelines (the docs checked name `budget_policy_id`).
- The serverless SKU filter in the SQL examples.
- Manager-role grants and whether they get usage applied.
- Group membership overlap (not visible to the guard).
- Nothing was applied, and no Databricks API was called.
