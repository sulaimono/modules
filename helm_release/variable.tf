variable "argocd_chart_version" {
  description = "ArgoCD chart version"
  type = string
}

variable "argocd_apps_chart_version" {
  description = "ArgoCD Apps chart version"
  type = string
}

variable "kube_prometheus_stack_chart_version" {
  description = "Kube Prometheus Stack chart version"
  type = string
}

variable "gitops_repo_url" {
  description = "GitOps repository URL"
  type        = string
}

variable "gitops_ssh_private_key" {
  description = "SSH private key for accessing the GitOps repository"
  type        = string
  sensitive   = true
}

variable "namespace" {
  description = "The namespace for ArgoCD"
  type        = string
}

variable "grafana_admin_password" {
  description = "Admin password for Grafana"
  type        = string
  sensitive   = true
}

variable "kube_prometheus_stack_version" {
  description = "The version of the kube-prometheus-stack Helm chart"
  type        = string
}

variable "slack_webhook_url" {
  description = "Slack webhook URL for Grafana alerts"
  type        = string
  sensitive   = true
}

variable "namespace_kube_prometheus_stack" {
  description = "The namespace for the kube-prometheus-stack Helm release"
  type        = string
}