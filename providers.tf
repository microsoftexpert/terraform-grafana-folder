# providers.tf — required_providers pin for terraform-grafana-folder (keystone + permission-item children)
terraform {
 required_version = ">= 1.12.0"

 required_providers {
 grafana = {
 source = "grafana/grafana"
 version = "~> 4.0"
 }
 }
}
