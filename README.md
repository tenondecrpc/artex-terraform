# artex-terraform

Terraform to run [ARTEX](https://github.com/BaaRai/ARTEX), an autonomous penetration testing
platform, in your own cloud account and test your own websites with it. Choose the deployment that
fits your company, fill in one file, and apply it.

> **Test only what you own or have written permission to test.** ARTEX attacks for real. Read
> [Before the first test](#before-the-first-test).

> **Status:** EC2 was deployed to a real account, with GitHub Actions, in January 2027. EKS has not been
> applied to a real account yet: its code only passes the checks, which use mocks of AWS. Try either
> in a test account first.

## Choose a deployment

| | [EC2](docs/ec2.md) | [EKS](docs/eks.md) |
| --- | --- | --- |
| **For** | Almost everybody: one team, some tests at a time | Companies that already work with Kubernetes |
| **What runs** | One instance with Docker Compose | A cluster with one node and the Helm chart of ARTEX |
| **Isolation of each test** | Containers and Docker networks | Pods, NetworkPolicy, and admission policies |
| **You pay for** | One instance, its disks, one public address | The same, plus the EKS control plane, a NAT gateway, and a small instance to enter |
| **You maintain** | Nothing day to day: Ubuntu installs its security updates | The version of Kubernetes and its add-ons |

If you are not sure, use EC2. You can also have both: `ec2_enabled` and
`eks_enabled`, in `terraform.tfvars`, say which.

**ECS is not offered.** ARTEX starts containers of its own for every test, and needs the Docker
engine or the Kubernetes API for that. [Why not ECS](docs/architecture.md#why-not-ecs) has the
details.

| Cloud | Status |
| --- | --- |
| AWS | EC2 and EKS |
| [Google Cloud](gcp) | Planned |
| [Azure](azure) | Planned |

## What every deployment guarantees

- **Nothing is open to the internet**, neither the console nor the API of the cluster. You reach them
  through AWS Session Manager, with your AWS identity.
- **One fixed outbound address**, the `ec2_egress_ip` or `eks_egress_ip` output, so that whoever
  watches the tested sites recognizes the traffic.
- **A test cannot reach the credentials of the cloud account.**
- **No secret in the Terraform state.** The API key of the LLM is entered in the console of ARTEX.
- **No access key.** People enter AWS with their own sign-in, and GitHub Actions with OIDC.
- **A fixed version of ARTEX**, `artex_version`, which only changes when you change it.
- **A record that does not depend on ARTEX**: VPC flow logs, kept for 90 days.

## Quick start

You need [Terraform](https://developer.hashicorp.com/terraform/install) 1.15 or later, the
[AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) with its
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html),
an AWS account, and an API key of an LLM provider. Sign in to AWS with `aws sso login`, and not with
an access key. On Windows, use WSL.

```bash
git clone https://github.com/tenondecrpc/artex-terraform.git
cd artex-terraform/aws/environments/dev
cp terraform.tfvars.example terraform.tfvars   # set the account and the Region
terraform init
terraform apply
```

That deploys EC2. [EKS](docs/eks.md#deploy) takes one more step, because the API of its cluster has no
public address. The guides of [EC2](docs/ec2.md) and [EKS](docs/eks.md) continue from there: the first
login, upgrades, backups, and how to remove everything.

To deploy it from GitHub, and approve each change with a button, see
[Deploy from GitHub Actions, without access keys](docs/github-actions.md).

## What is where

```
aws/
├── bootstrap/          What lets GitHub Actions enter AWS, without access keys
├── environments/
│   └── dev/            What you run: one Terraform root, with one state and one terraform.tfvars
└── modules/            What the environments are made of
    ├── networking/       A VPC, for EC2 or for EKS
    ├── ec2/              One instance with ARTEX
    ├── eks/              A cluster with one node, and the tunnel to its API
    └── eks-app/          ARTEX in that cluster
```

There is one environment, `dev`. If you ever need another, it is
[a copy of that folder](CONTRIBUTING.md#add-an-environment).

## Before the first test

1. **Have the permission in writing**, with the domains, the dates, and a contact. Being a customer
   of a site, or its developer, is not permission.
2. **Read the policy of the cloud.** AWS lets you
   [test your own resources](https://aws.amazon.com/security/penetration-testing/) in the services
   it lists, without asking. It never allows denial of service or flooding. If a site is hosted
   elsewhere, or behind a CDN, the rules of that provider apply too.
3. **Start with a copy of the site**, not with production. A test can create data, lock accounts,
   and send emails.
4. **Give that outbound address** to whoever watches the sites.
5. **In ARTEX, limit each task to its domains, and turn Turbo mode off** when you create it: it
   approves the requests of the agent without asking you, and the console turns it on by default.

What ARTEX sees of the tested sites goes to the LLM provider that you configure. Check that your
company allows it.

## More

- [Architecture and decisions](docs/architecture.md)
- [Deploy from GitHub Actions](docs/github-actions.md)
- [Where the Terraform state is](docs/state.md)
- [Contributing](CONTRIBUTING.md)
- [Security](SECURITY.md)

## License

[Apache 2.0](LICENSE). ARTEX is a separate project with its own license, AGPL-3.0: this repository
downloads it when you deploy, and includes none of its code.
