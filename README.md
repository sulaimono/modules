# modules

Reusable Terraform modules for the 3-tier app. Together they build an EKS Auto Mode cluster on AWS and install Argo CD and monitoring on it.

| Module | What it creates | Provider |
|---|---|---|
| [`aws_vpc`](./aws_vpc) | VPC, 2 public and 2 private subnets in zones `a` and `b`, an internet gateway, one NAT gateway, and route tables. Subnets are tagged for Kubernetes load balancers. | `hashicorp/aws ~> 6.0` |
| [`aws_iam`](./aws_iam) | The EKS cluster role and node role, with the AWS managed policies Auto Mode needs. | `hashicorp/aws ~> 6.0` |
| [`aws_eks`](./aws_eks) | An EKS cluster in Auto Mode (`general-purpose` node pool, block storage and load balancing on) in the private subnets, plus cluster-admin access entries. | `hashicorp/aws ~> 6.0` |
| [`helm_release`](./helm_release) | Argo CD, the Argo CD `Application`s (Argo CD itself and `realmile`), and `kube-prometheus-stack`. See its [README](./helm_release/README.md). | `hashicorp/helm ~> 3.0` |

All modules need Terraform `>= 1.10`. None of them configure a provider or backend: the calling root module does that.

## How they fit together

```text
aws_vpc ──► priv_subnet1, priv_subnet2 ──┐
                                         ├──► aws_eks ──► (cluster) ──► helm_release
aws_iam ──► cluster_role_arn,            │
            node_role_arn ───────────────┘
```

Apply them in that order: VPC and IAM first, then EKS, then the Helm releases once the cluster is up.

## Usage

Reference a module from this repo by path and pin a tag:

```hcl
module "vpc" {
  source = "git::https://github.com/username/repo.git//aws_vpc?ref=v1.0.0"

  project_name            = var.project_name
  aws_region              = var.aws_region
  cidr_block              = var.cidr_block
  pub_subnet1_cidr_block  = var.pub_subnet1_cidr_block
  pub_subnet2_cidr_block  = var.pub_subnet2_cidr_block
  priv_subnet1_cidr_block = var.priv_subnet1_cidr_block
  priv_subnet2_cidr_block = var.priv_subnet2_cidr_block
}

module "iam" {
  source = "git::https://github.com/username/repo.git//aws_iam?ref=v1.1.0"

  project_name = var.project_name
}

module "eks" {
  source = "git::https://github.com/username/repo.git//aws_eks?ref=v1.0.0"

  project_name       = var.project_name
  cluster_version    = var.cluster_version
  cluster_role_arn   = module.iam.cluster_role_arn
  node_role_arn      = module.iam.node_role_arn
  priv_subnet1       = module.vpc.priv_subnet1
  priv_subnet2       = module.vpc.priv_subnet2
  cluster_admin_arns = var.cluster_admin_arns
}
```

For `helm_release`, see the usage example in [helm_release/README.md](./helm_release/README.md). The Helm provider in the root module should point at the cluster through `module.eks.cluster_endpoint`, `module.eks.cluster_certificate_authority` and `module.eks.cluster_name`.

## Module reference

### aws_vpc

| Input | Description |
|---|---|
| `project_name` | Project name, used in resource names and tags. |
| `aws_region` | AWS region. Subnets go in `<region>a` and `<region>b`. |
| `cidr_block` | VPC CIDR block. |
| `pub_subnet1_cidr_block`, `pub_subnet2_cidr_block` | CIDR blocks for the public subnets. |
| `priv_subnet1_cidr_block`, `priv_subnet2_cidr_block` | CIDR blocks for the private subnets. |

Outputs: `project_name`, `aws_region`, `vpc_id`, `vpc_cidr_block`, `pub_subnet1`, `pub_subnet2`, `priv_subnet1`, `priv_subnet2`.

### aws_iam

| Input | Description |
|---|---|
| `project_name` | Project name, used in role names. |

Outputs: `cluster_role_arn`, `node_role_arn`.

### aws_eks

| Input | Description |
|---|---|
| `project_name` | Project name. The cluster is named `<project_name>-cluster`. |
| `cluster_version` | Kubernetes version. |
| `cluster_role_arn` | Cluster IAM role ARN (from `aws_iam`). |
| `node_role_arn` | Node IAM role ARN (from `aws_iam`). |
| `priv_subnet1`, `priv_subnet2` | Private subnet IDs (from `aws_vpc`). |
| `cluster_admin_arns` | IAM principal ARNs to grant `AmazonEKSClusterAdminPolicy`. |

Outputs: `cluster_name`, `cluster_endpoint`, `cluster_certificate_authority`.

### helm_release

See [helm_release/README.md](./helm_release/README.md).

## Notes

- The EKS API endpoint is public and open to `0.0.0.0/0` (marked temporary in the code). Restrict `public_access_cidrs` before production use.
- There is one NAT gateway, in a single zone. If that zone fails, the private subnets lose outbound internet access.
- `*.tfvars` and state files are ignored by git. Keep secrets out of the repo.

## Versioning

Releases are tagged (current: `v1.0.0`). Changes only reach a caller after a new tag is pushed and the caller's `?ref=` is updated.
