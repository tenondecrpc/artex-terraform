# Guide for coding agents

Terraform that deploys [ARTEX](https://github.com/BaaRai/ARTEX), a platform that attacks websites with
permission, on AWS: on EC2, on EKS, or on both. The repository is public.

Read [CONTRIBUTING.md](CONTRIBUTING.md) before you change anything: its rules are for you too. The
reasons behind the design are in [docs/architecture.md](docs/architecture.md).

## Where things go

| Change | Place |
| --- | --- |
| What is deployed, and its values | `aws/environments/dev/` |
| How it is made | `aws/modules/{networking,ec2,eks,eks-app}/` |
| What GitHub may do in AWS | `aws/bootstrap/github.yaml` |
| How GitHub deploys | `scripts/deploy.sh` and `.github/workflows/deploy.yml` |
| How people use it | `docs/ec2.md` and `docs/eks.md` |

## Check your work

```bash
./scripts/check.sh                            # everything, as CI does: no AWS account needed
terraform -chdir=aws/modules/eks test         # one module, after check.sh ran once
```

Do not say that a change is done until `check.sh` passes. The tests replace AWS with mocks, so say also
what was not tried in a real account.

## Never, unless the person asks for it

- Run `terraform apply`, `terraform destroy`, or the `Deploy ARTEX` workflow. They cost money, and can delete
  findings that have no copy.
- Commit or push.
- Print or copy what is in `terraform.tfvars`, the state, or a plan: they have the real account.
- Weaken a check, a test, or a permission so that something passes.

## Easy to break

- **Names are permissions.** `github.yaml` allows by name and by tag, such as `artex-*-instance-role`. A
  new kind of resource, or another name, may need a change there.
- **`deploy.sh` knows some addresses**, such as `module.eks_app` and `aws_ebs_volume.data`: with them it
  refuses a plan that would lose data. If you rename one, change it there too.
- **`artex_version` is read by `terraform init`**, which downloads the chart. After changing it, run
  `init` again.
- **The API of the cluster is private.** Terraform enters through the tunnel of `eks_tunnel_command`.

## Style

Simple English, short sentences, and comments that say why, not what. Prefer less code: no option that
nobody asked for. If a change alters what a person does, update its guide in the same change.
