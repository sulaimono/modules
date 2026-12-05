output "argoCD_version" {
    description = "The version of ArgoCD installed"
    value = helm_release.argocd.version
}

output "argoCD_apps_version" {
    description = "The version of ArgoCD Apps installed"
    value = helm_release.argocd_self.version
}