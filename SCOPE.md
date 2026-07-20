# SCOPE.md — terraform-grafana-folder

## Design intent

Manages a Grafana folder and its full permission set as one unit, rendering one
`grafana_folder_permission_item` resource per principal, so a caller who owns a folder's lifecycle also
owns exactly who can access it — and adding or removing a single principal's binding never disturbs any
other binding's state.

## In scope

- `grafana_folder` (single, keystone `this`)
- `grafana_folder_permission_item` (`for_each`, keyed map, one resource per principal — `role` / `team` /
  `user`, mutually exclusive per entry)

## Out of scope / consumed by id

- Dashboards placed in this folder — owned by `terraform-grafana-dashboard`, consumed by reference via this
  module's `uid` output as their `folder_uid` input.
- Alert rule groups scoped to this folder — owned by `terraform-grafana-alerting-rule-group`, consumed by
  reference via `folder_uid`.
- Synthetic Monitoring checks associated with this folder, where applicable — owned by
  `terraform-grafana-synthetic-monitoring-check`, consumed by reference via `folder_uid`.
- Teams, users, and service accounts referenced as permission principals — owned by
  `terraform-grafana-team` / `terraform-grafana-user` / `terraform-grafana-service-account`; consumed here only by
  their stable identity (team UID, user ID, service account ID), never re-created.
- A parent folder, for nested folders — consumed by reference (`parent_folder_uid`) from another instance
  of this same module; this module does not model folder nesting as an owned child of itself.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `team` (permission principal) | `string` | `terraform-grafana-team` — recommend `tostring(team_id)`, its secondary output (see Provider gotchas below for the unresolved `team_id` vs. `team_uid` ambiguity; this module's own `team_uid` primary output was NOT used here) |
| `user` (permission principal, human) | `string` | `terraform-grafana-user`'s `user_id` primary output, wrapped in `tostring(...)` (it is a Number) |
| `user` (permission principal, service account) | `string` | `terraform-grafana-service-account`'s `id` primary output (already a string) |
| `parent_folder_uid` (optional, nested folders) | `string` | `terraform-grafana-folder` (this module's own `uid` output, from a separately-applied parent instance) |

## 🔑 Required Grafana Auth & Scope

Grafana core auth (see this suite's Authentication model, "Grafana core auth" table) — the `auth`
provider argument (Service Account token). Casey's least-privilege convention for this module is an
**Editor/Admin**-scoped Service Account token: **Editor** is sufficient to create and rename the folder
itself; **Admin** is required if this module's permission bindings grant Admin-level access to any other
principal, since a token cannot grant a permission level higher than its own. Choose the narrower Editor
scope when this module's calling root module only ever grants Viewer/Editor bindings; step up to Admin
only when an Admin-level binding is actually rendered.

## Grafana Prerequisites

- `parent_folder_uid` requires the **`nestedFolders`** feature flag enabled on the target Grafana
  instance. Only relevant when the caller sets this field — treat as feature-gated, not universally
  available, and document accordingly in variables.tf.
- `prevent_destroy_if_not_empty` requires **Grafana 10.2 or later**. Version-gate this field's
  documentation; do not assume every target instance is new enough to support it.
- Folder identity (`uid`) is scoped per org/stack, not global — confirm the target org/stack context
  (e.g. via an `org_id`-scoping convention, where the calling root module wires one from
  `terraform-grafana-organization`) before applying.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `uid` (primary) | Folder's stable UID | `terraform-grafana-dashboard` (`folder_uid` input), `terraform-grafana-alerting-rule-group` (`folder_uid` input), `terraform-grafana-synthetic-monitoring-check` (`folder_uid` input, where applicable), and a subsequent instance of `terraform-grafana-folder` itself when nesting (as `parent_folder_uid`) |
| `id` | The provider's own resource id — a **String** in the live v4.40.1 schema ("The ID of this resource"), not the numeric legacy ID earlier planning assumed | Informational only — prefer `uid` for all cross-module wiring |
| `title` | Folder display name | Informational |
| `url` | Full URL of the folder in the Grafana UI | Informational / linking |
| `permission_bindings` (map, from the `grafana_folder_permission_item` `for_each` map) | Binding state per principal | Informational / drift-detection only; not typically consumed by other modules |

## Provider gotchas

- `grafana_folder.uid` is **optional + computed**: the caller may set a custom `uid`, but changing an
  existing `uid` forces replacement — it is this resource's stable identity everywhere else in the API and
  in every sibling module's `folder_uid` consumption. Treat as immutable-after-set.
- `grafana_folder.parent_folder_uid` requires the `nestedFolders` feature flag — see Grafana
  Prerequisites above.
- `grafana_folder.prevent_destroy_if_not_empty` requires Grafana 10.2+ — see Grafana Prerequisites above;
  do not expose this field unconditionally without a version note.
- This module uses **`grafana_folder_permission_item`** (one resource per principal — `for_each`-idiomatic
  per this suite's "never `count`" mandate) rather than **`grafana_folder_permission`** (a single whole-list
  resource holding one `permissions` set block for the entire folder). The whole-list resource was
  considered and rejected for this module: it re-renders the entire permission set on every apply, which
  does not compose safely when different callers/`for_each` iterations add or remove individual principals
  independently — a caller adding one principal through the whole-list resource risks clobbering bindings
  it does not know about. `_item` avoids this by giving each principal binding independent resource
  identity and lifecycle.
- Each `grafana_folder_permission_item` requires `folder_uid` (required), `permission` (required), and
  **exactly one** of `role` / `team` / `user` (mutually exclusive). `variables.tf` must enforce the
  "exactly one of three" constraint with a `validation {}` block, since the live provider schema only
  enforces this at apply time, not at plan time.
- Folder identity (`uid`) is stack/org-specific — the same `uid` string has no meaning across two
  different Grafana instances or stacks; do not assume portability of a `uid` value between environments.
- `grafana_folder.id` is confirmed against the live schema (v4.40.1) to be a
  **String** ("The ID of this resource"), correcting this SCOPE.md's original assumption of a numeric
  legacy ID. This module's `id` output reflects that String type verbatim; `uid` remains the recommended
  cross-module identity.
- **Unresolved identity-type ambiguity for `grafana_folder_permission_item.team` / `.user`:** the live
  provider docs' own example usage passes `team = grafana_team.team.id` and `user = grafana_user.user.id`
  — the resources' own `id` attributes, not `team_uid`. Both `grafana_folder_permission` and
  `grafana_folder_permission_item` link to the *legacy* folder-permissions HTTP API in their docs, which is
  evidence (not a schema-confirmed fact) that these fields expect the string form of the legacy numeric ID
  (`tostring(team_id)` / `tostring(user_id)`), not `team_uid`. This module's README documents
  `tostring(team_id)` / `tostring(user_id)` / the service account's own `id` output as the practical wiring
  recommendation, flagged explicitly as unverified against a live `plan`.

## Design decisions

- **Composite:** keystone `grafana_folder.this` plus the `for_each`-keyed `grafana_folder_permission_item`
  map, keyed by principal identity (e.g. `"team:<uid>"`, `"user:<id>"`, `"role:<role>"`) so adding or
  removing one principal's binding never re-indexes or disturbs any other binding — directly satisfying
  this suite's "never `count`" mandate.
- **Secure default:** the permission bindings map defaults to an empty map (`{}`) — an empty call produces
  a folder with no explicit non-owner bindings beyond whatever Grafana's own default folder ACL implies,
  consistent with the Secure-by-default table's least-privilege posture. This module requires the caller to
  specify every binding explicitly, including its permission level, rather than defaulting any binding's
  permission to `Admin`.
- **Per-binding `org_id` falls back to the folder's own `org_id`.** `main.tf` renders each binding's
  `org_id` as `each.value.org_id != null ? each.value.org_id : try(var.folder.org_id, null)` — a ternary,
  not `try()` alone, since a null per-binding `org_id` is a valid (non-erroring) value and `try()` only
  falls through on evaluation errors. This keeps a binding in the same org/stack scope as the folder it
  protects unless the caller explicitly overrides it per binding.
