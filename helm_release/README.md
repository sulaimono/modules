# helm_release module

Installs the cluster add-ons for the 3-tier app on an existing EKS cluster, using Helm:

| Release | Chart | Namespace | What it does |
|---|---|---|---|
| `argocd` | [`argo-cd`](https://github.com/argoproj/argo-helm/tree/main/charts/argo-cd) | `argocd` (created) | Installs Argo CD and registers the GitOps repository (SSH) as `gitops`. |
| `argocd-self` | [`argocd-apps`](https://github.com/argoproj/argo-helm/tree/main/charts/argocd-apps) | `argocd` | Creates two Argo CD `Application`s: `argocd` (Argo CD manages itself) and `realmile` (the application). |
| `kube-prometheus-stack` | [`kube-prometheus-stack`](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack) | `var.namespace_kube_prometheus_stack` (created) | Prometheus, Grafana and Alertmanager, with Slack alerts. |

## How it works

1. **Argo CD** is installed from `config/argocd-values.yaml`, plus the GitOps repo credentials passed in by Terraform. The release uses `atomic = true` and `wait = true`, so a failed install is rolled back.
2. **argocd-self** hands over to GitOps. After this, both Argo CD and the app are kept in sync with Git (`prune` and `selfHeal` on):
   - `argocd`: the `argo-cd` chart at `var.argocd_chart_version`, with values read from `config/argocd-values.yaml` **in the GitOps repo** (`main` branch).
   - `realmile`: the root (`.`) of the GitOps repo on `main`, deployed to `var.namespace`.
3. **Monitoring** is installed from `config/monitoring-values.yaml`. Terraform adds the Grafana admin password and an `alertmanager-notifiers` secret holding the Slack webhook (key `slack-webhook`).

## Requirements

| Name | Version |
|---|---|
| Terraform | `>= 1.10` |
| `hashicorp/helm` provider | `~> 3.0` |

The module does not configure the Helm provider. The calling root module must set one up that points at the EKS cluster.

The GitOps repository must contain `config/argocd-values.yaml` on `main`, because the self-managed Argo CD `Application` reads its values from there.

## Usage

```hcl
module "helm_release" {
  source = "../../modules/helm_release"
  # or a pinned remote copy:
  # source = "git::https://github.com/sulaimono/modules.git//helm_release?ref=v1.0.0"

  argocd_chart_version          = "7.7.0"
  argocd_apps_chart_version     = "2.0.2"
  kube_prometheus_stack_version = "66.2.1"

  gitops_repo_url        = "git@github.com:<org>/<gitops-repo>.git"
  gitops_ssh_private_key = var.gitops_ssh_private_key

  namespace                       = "realmile"
  namespace_kube_prometheus_stack = "monitoring"

  grafana_admin_password = var.grafana_admin_password
  slack_webhook_url      = var.slack_webhook_url

  depends_on = [module.eks]
}
```

The chart versions above are examples. Pin the versions you have tested.

## Inputs

| Name | Description | Type | Sensitive | Required |
|---|---|---|---|---|
| `argocd_chart_version` | `argo-cd` chart version. Also used as the target revision of the self-managed Argo CD `Application`. | `string` | no | yes |
| `argocd_apps_chart_version` | `argocd-apps` chart version. | `string` | no | yes |
| `kube_prometheus_stack_version` | `kube-prometheus-stack` chart version. | `string` | no | yes |
| `gitops_repo_url` | SSH URL of the GitOps repository. | `string` | no | yes |
| `gitops_ssh_private_key` | SSH private key Argo CD uses to read the GitOps repository. | `string` | yes | yes |
| `namespace` | Namespace the `realmile` application is deployed to. | `string` | no | yes |
| `namespace_kube_prometheus_stack` | Namespace for the monitoring stack. Created if missing. | `string` | no | yes |
| `grafana_admin_password` | Grafana `admin` user password. | `string` | yes | yes |
| `slack_webhook_url` | Slack incoming webhook URL used by Alertmanager. | `string` | yes | yes |

## Outputs

| Name | Description |
|---|---|
| `argoCD_version` | Version of the `argo-cd` chart installed. |
| `argoCD_apps_version` | Version of the `argocd-apps` chart installed. |

## Values files

| File | Used by | Notes |
|---|---|---|
| `config/argocd-values.yaml` | `argocd` release | `server.insecure: true` (TLS ends at the load balancer), `ClusterIP` service, ingress off. Set `global.domain` to your real hostname. HA settings are commented out. |
| `config/monitoring-values.yaml` | `kube-prometheus-stack` release | Control-plane scraping is off (EKS Auto Mode). 7-day retention. Scrapes the `realmile` API Service (label `app: api`, port name `http`, path `/metrics`). Alerts go to Slack; `Watchdog` goes to a `null` receiver. |

## Accessing the tools

Argo CD and Grafana are exposed as `ClusterIP` only. Use port-forwarding:

```bash
# Argo CD (user: admin)
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
kubectl -n argocd port-forward svc/argocd-server 8080:80

# Grafana (user: admin, password: var.grafana_admin_password)
kubectl -n <namespace_kube_prometheus_stack> port-forward svc/kube-prometheus-stack-grafana 3000:80
```

## Security notes

- `gitops_ssh_private_key`, `grafana_admin_password` and `slack_webhook_url` are marked sensitive, but they are still written to Terraform state and to the Helm release secrets in the cluster. Use an encrypted remote state backend with restricted access.
- Pass these values in through environment variables (`TF_VAR_...`) or a secrets manager. Do not commit them in `.tfvars` files.
