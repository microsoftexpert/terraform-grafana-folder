# variables.tf — deeply-typed input schema for terraform-grafana-folder
#
# Live schema verified against grafana/grafana v4.40.1:
# - grafana_folder
# - grafana_folder_permission_item
# - grafana_folder_permission — the rejected whole-list alternative,
# reviewed only so main.tf's header comment and README Architecture Notes describe it accurately.
#
# Field mapping below is grounded directly in the live provider schema.

variable "folder" {
 description = <<-DESC
 Configuration for the keystone grafana_folder.this resource.

 title = (Required) The folder's display title.
 uid = (Optional) Unique identifier. When omitted, Grafana generates one
 server-side. If you set a value, treat it as immutable thereafter —
 the live provider schema lists `uid` as Optional with no documented
 default, consistent with "optional and computed if absent"; this suite's
 accumulated Known schema gotchas record (cross-checked during prior
 authoring) confirms changing an EXISTING uid forces
 replacement of the folder, since uid is this resource's stable
 identity everywhere else in the API and in every sibling module's
 folder_uid consumption. Note: the rendered tfplugindocs page fetched
 this session does not itself display a separate "Force new" annotation
 for this field (that detail is a schema-level RequiresReplace flag not
 always surfaced in the markdown rendering) — this is flagged as a
 cross-session-confirmed fact, not something re-derived from this
 session's raw doc fetch alone.
 org_id = (Optional) Organization ID scoping this folder. When omitted, the
 default organization is used for basic auth, or the organization
 that owns the caller's service account for token auth. Exposed
 explicitly per our narrowest-explicit-scope convention (this suite's
 secure-by-default convention, "Org/stack scope" row) — never rely on whatever
 org the aliased provider instance defaults to.
 parent_folder_uid = (Optional) UID of a parent folder, for nested folders. Requires the
 **nestedFolders** feature flag enabled on the target Grafana
 instance — see README §8 Grafana Prerequisites. Typically wired from
 a separately-applied instance of this same module's own `uid`
 output.
 prevent_destroy_if_not_empty = (Optional, default false) Prevent deletion of the folder if it still
 contains dashboards or alert rules. Requires **Grafana 10.2 or
 later** — see README §8 Grafana Prerequisites. Left `false` by
 default per the provider's own documented default; opt in explicitly
 once the target instance's version is confirmed.
 DESC
 type = object({
 title = string
 uid = optional(string)
 org_id = optional(string)
 parent_folder_uid = optional(string)
 prevent_destroy_if_not_empty = optional(bool, false)
 })

 validation {
 condition = length(trimspace(var.folder.title)) > 0
 error_message = "folder.title must be a non-empty string — Grafana requires a display title for every folder."
 }
}

variable "permissions" {
 description = <<-DESC
 Optional map of grafana_folder_permission_item bindings, keyed by a caller-chosen stable string (e.g.
 "role:viewer", "team:<team_uid>", "user:<user_id>") — the key is never re-derived by this module and
 must remain stable across applies so adding or removing one principal's binding never disturbs any
 other binding's Terraform resource identity (this suite's "never count" mandate).

 Defaults to an empty map ({}) — the secure, empty-call default for this module is a folder with no
 explicit non-owner bindings rendered at all, beyond whatever Grafana's own default folder ACL implies
 (this suite's secure-by-default convention, "Team/role permissions" row: least-privilege by default, caller must
 explicitly grant more). Every binding's permission level must be stated explicitly; none defaults to
 Admin.

 Each entry:
 permission = (Required) One of "View", "Edit", "Admin" — the permission level granted to this
 principal on the folder.
 role = (Optional) One of "Viewer", "Editor", "Admin" — grants the permission to every user
 holding this basic role in the org. Mutually exclusive with team/user.
 team = (Optional) The team's `id` per the provider's own documented example usage
 (`team = grafana_team.team.id`) — evidenced (not 100% schema-confirmed) to be the
 string form of the team's numeric legacy ID, since both grafana_folder_permission and
 grafana_folder_permission_item link to the *legacy* folder-permissions HTTP API in
 their own docs. Wire as `tostring(module.<team>.team_id)` from terraform-grafana-team,
 NOT its `team_uid` primary output — verify with a live plan before depending on this in
 production, since neither provider doc states explicitly whether `team`/`user` expect
 the UID or the legacy numeric form. Mutually exclusive with role/user.
 user = (Optional) A user or service account id (as a string) — wire as
 `tostring(module.<user>.user_id)` from terraform-grafana-user (its `user_id` output is a
 Number and needs explicit conversion), or directly as
 `module.<service_account>.id` from terraform-grafana-service-account (already a string;
 that module's own README documents its `id` output as the principal identity sibling
 modules including this one should consume). Mutually exclusive with role/team.
 org_id = (Optional) Per-binding Organization ID override. When omitted, falls back to
 `var.folder.org_id` (keeping the binding in the same org/stack scope as the folder it
 protects) rather than the provider's own instance-wide default — see main.tf's renderer.

 Exactly one of role/team/user must be set per entry — enforced below via validation {} since the live
 provider schema only enforces this "conflicts with" constraint at apply time, not at plan time.
 DESC
 type = map(object({
 permission = string
 role = optional(string)
 team = optional(string)
 user = optional(string)
 org_id = optional(string)
 }))
 default = {}

 validation {
 condition = alltrue([
 for k, v in var.permissions: contains(["View", "Edit", "Admin"], v.permission)
 ])
 error_message = "Each permissions[*].permission must be one of \"View\", \"Edit\", \"Admin\" — re-verify this enum against the live grafana_folder_permission_item schema before adding new values."
 }

 validation {
 condition = alltrue([
 for k, v in var.permissions: v.role == null || contains(["Viewer", "Editor", "Admin"], v.role)
 ])
 error_message = "Each permissions[*].role, when set, must be one of \"Viewer\", \"Editor\", \"Admin\" — Grafana's basic role names."
 }

 validation {
 condition = alltrue([
 for k, v in var.permissions: length([for x in [v.role, v.team, v.user]: x if x != null]) == 1
 ])
 error_message = "Each permissions entry must set EXACTLY ONE of role, team, or user — grafana_folder_permission_item conflicts if more than one (or none) of these mutually exclusive fields is set for the same binding."
 }
}
