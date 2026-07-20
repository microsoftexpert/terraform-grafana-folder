# outputs.tf — primary_output first, then id/title/url, then the per-principal binding reference map for
# terraform-grafana-folder

output "uid" {
 description = "Primary output. This folder's stable UID (grafana_folder.this.uid) — the identity every sibling module consuming this folder by reference (terraform-grafana-dashboard, terraform-grafana-alerting-rule-group, terraform-grafana-synthetic-monitoring-check, and a subsequent instance of this same module for nested folders) wires as folder_uid / parent_folder_uid. Stack/org-specific — do not assume portability of this value between environments."
 value = grafana_folder.this.uid
}

output "id" {
 description = "The provider's own resource id (grafana_folder.this.id) — a String per the live v4.40.1 schema, not a legacy numeric ID as earlier planning assumed; confirm the exact format (observed to mirror uid, or an org-qualified composite, depending on provider version) before relying on it for anything beyond informational/logging use. Prefer uid for all cross-module wiring."
 value = grafana_folder.this.id
}

output "title" {
 description = "Pass-through of this folder's configured display title. Informational only — not a stable cross-module identity reference."
 value = grafana_folder.this.title
}

output "url" {
 description = "The full URL of the folder in the Grafana UI (grafana_folder.this.url). Informational/linking use only."
 value = grafana_folder.this.url
}

output "permission_bindings" {
 description = "Map, keyed identically to var.permissions, of each grafana_folder_permission_item binding's provider-assigned id. Informational / drift-detection only — no sibling module in this library consumes this by reference."
 value = { for k, v in grafana_folder_permission_item.bindings: k => v.id }
}
