# artex-terraform

[Español](README.es.md)

Terraform to run [ARTEX](https://github.com/BaaRai/ARTEX), an autonomous penetration testing
platform, in your own cloud account and test your own websites with it. Choose the deployment that
fits your company, fill in one file, and apply it.

> **Test only what you own or have written permission to test.** ARTEX attacks for real. Read
> [Before the first test](#before-the-first-test).

> **Status:** the code passes its checks, which use mocks of AWS. It has not been applied to a real
> account yet. Try it in a test account first.

## Choose a deployment

| | [EC2](aws/deployments/ec2) | [EKS](aws/deployments/eks) |
| --- | --- | --- |
| **For** | Almost everybody: one team, some tests at a time | Companies that already work with Kubernetes |
| **What runs** | One instance with Docker Compose | A cluster with one node and the Helm chart of ARTEX |
| **Isolation of each test** | Containers and Docker networks | Pods, NetworkPolicy, and admission policies |
| **You pay for** | One instance, its disks, one public address | The same, plus the EKS control plane and a NAT gateway |
| **You maintain** | Nothing day to day: Ubuntu installs its security updates | The version of Kubernetes and its add-ons |
| **Steps** | One `terraform apply` | Two: the cluster, and then ARTEX |

If you are not sure, use EC2.

**ECS is not offered.** ARTEX starts containers of its own for every test, and needs the Docker
engine or the Kubernetes API for that. [Why not ECS](docs/architecture.md#why-not-ecs) has the
details.

| Cloud | Status |
| --- | --- |
| AWS | EC2 and EKS |
| [Google Cloud](gcp) | Planned |
| [Azure](azure) | Planned |

## What every deployment guarantees

- **Nobody reaches the console from the internet.** You open it through AWS Systems Manager or
  `kubectl`, with your AWS identity.
- **One fixed outbound address**, the `egress_ip` output, so that whoever watches the tested sites
  recognizes the traffic.
- **A test cannot reach the credentials of the cloud account.**
- **No secret in the Terraform state.** The API key of the LLM is entered in the console of ARTEX.
- **No access key.** People enter AWS with their own sign-in, and GitHub Actions with OIDC.
- **Fixed versions**: ARTEX comes from a commit, and its images from a full version.
- **A record that does not depend on ARTEX**: VPC flow logs, kept for 90 days.

## Quick start with EC2

You need [Terraform](https://developer.hashicorp.com/terraform/install) 1.12 or later, the
[AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) with its
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html),
an AWS account, and an API key of an LLM provider. Sign in to AWS with `aws sso login`, and not with
an access key.

```bash
git clone https://github.com/tenondecrpc/artex-terraform.git
cd artex-terraform/aws/deployments/ec2
cp terraform.tfvars.example terraform.tfvars   # set the account, the Region, and the environment
terraform init
terraform apply
```

[The guide of that deployment](aws/deployments/ec2) continues from there: the first login, upgrades,
backups, and how to remove everything.

To deploy it from GitHub, and approve each change with a button, see
[Deploy from GitHub Actions, without access keys](docs/github-actions.md).

## Before the first test

1. **Have the permission in writing**, with the domains, the dates, and a contact. Being a customer
   of a site, or its developer, is not permission.
2. **Read the policy of the cloud.** AWS lets you
   [test your own resources](https://aws.amazon.com/security/penetration-testing/) in the services
   it lists, without asking. It never allows denial of service or flooding. If a site is hosted
   elsewhere, or behind a CDN, the rules of that provider apply too.
3. **Start with a copy of the site**, not with production. A test can create data, lock accounts,
   and send emails.
4. **Give the `egress_ip`** to whoever watches the sites.
5. **In ARTEX, limit each task to its domains, and turn Turbo mode off** when you create it: it
   approves the requests of the agent without asking you, and the console turns it on by default.

What ARTEX sees of the tested sites goes to the LLM provider that you configure. Check that your
company allows it.

## Several environments

One deployment is used for as many environments as you need, each with its own `environment`, its own
variables, and its own state: see [docs/environments.md](docs/environments.md).

## More

- [Architecture and decisions](docs/architecture.md)
- [Deploy from GitHub Actions](docs/github-actions.md)
- [Contributing](CONTRIBUTING.md)
- [Security](SECURITY.md)

## License

[Apache 2.0](LICENSE). ARTEX is a separate project with its own license, AGPL-3.0: this repository
downloads it when you deploy, and includes none of its code.
