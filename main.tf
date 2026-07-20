# main.tf — thin renderer for terraform-grafana-folder
#
# Keystone: grafana_folder.this (title, optional uid/org_id/parent_folder_uid/
# prevent_destroy_if_not_empty). Child: grafana_folder_permission_item.bindings, for_each over the
# var.permissions keyed map — one resource per principal, never count, so adding or removing a single
# binding never re-indexes or disturbs any other binding's state.
#
# This module deliberately uses grafana_folder_permission_item, NOT grafana_folder_permission (the
# whole-list alternative that renders the entire permission set as one resource via a `permissions` block
# set). The whole-list resource re-applies its full set on every apply and removes any binding not present
# in that same apply — it does not compose safely across independent for_each iterations or independent
# callers adding principals over time. See SCOPE.md's Provider gotchas / README Architecture Notes for the
# full rationale.

resource "grafana_folder" "this" {
 title = var.folder.title
 uid = try(var.folder.uid, null)
 org_id = try(var.folder.org_id, null)
 parent_folder_uid = try(var.folder.parent_folder_uid, null)
 prevent_destroy_if_not_empty = var.folder.prevent_destroy_if_not_empty
}

# One grafana_folder_permission_item per principal. org_id per binding falls back to var.folder.org_id
# (keeping the binding in the same org/stack scope as the folder it protects) when the binding itself
# doesn't override it — a ternary, not try(), since a null per-binding org_id is a valid (not erroring)
# value and try() only falls through on evaluation errors, not on null.
resource "grafana_folder_permission_item" "bindings" {
 for_each = var.permissions

 folder_uid = grafana_folder.this.uid
 permission = each.value.permission
 role = try(each.value.role, null)
 team = try(each.value.team, null)
 user = try(each.value.user, null)
 org_id = each.value.org_id != null ? each.value.org_id: try(var.folder.org_id, null)
}
