# Environment: dev

The only environment for now: one Terraform root, with one state, for everything that ARTEX has in
AWS. [EC2](../../../docs/ec2.md) and [EKS](../../../docs/eks.md) have the steps.

| File | What it has |
| --- | --- |
| `terraform.tfvars` | Your values. Copy it from `terraform.tfvars.example`; git ignores it |
| `networking.tf` | One VPC for each deployment |
| `ec2.tf` | ARTEX on one instance |
| `eks.tf` | The cluster, and ARTEX in it |

`ec2_enabled` and `eks_enabled`, in `terraform.tfvars`, say what is deployed: one of them, or both.
