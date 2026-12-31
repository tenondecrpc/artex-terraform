# Contributing

## Set up

Install Terraform, TFLint, Trivy, Gitleaks, ShellCheck, and pre-commit. The versions that CI uses are
in `scripts/install-ci-tools.sh`. Then, once per clone:

```bash
pre-commit install
```

## Check a change

```bash
./scripts/check.sh
```

It is the same that CI runs, and it needs no AWS account. A missing tool is a failure. If you also
applied the change to a real account, say so in the pull request.

## Rules

- **`deployments/` is what people run, and `modules/` is what the deployments share.** A module
  configures no provider.
- **Every resource is named `<project_name>-<deployment>-<environment>-<what it is>`**, such as
  `artex-ec2-dev-instance-role`, so that two deployments fit in one account. The values
  of all of them are in one file, `aws/terraform.tfvars`, and each deployment has a link to it.
- **What must always hold is not an option.** No inbound access, encryption, and the isolation of the
  tasks are fixed in the modules and covered by a test.
- **No secret goes through Terraform**, unless it is ephemeral and write-only.
- **No access key of any cloud, anywhere.** GitHub enters with OIDC, and people with their own
  sign-in. `check.sh` refuses the keys, any secret of GitHub that is not there only to be hidden in
  the logs, and a workflow that enters a cloud without a person who starts it.
- **Versions are fixed**: ARTEX by commit, the actions of GitHub by commit, and the providers by the
  lock file of each deployment.
- **A finding of Trivy is fixed.** If it does not apply, `#trivy:ignore:<ID>` goes with a comment that
  says why.
- **Do not copy code of ARTEX here.** Its license is AGPL-3.0, and the one of this repository is
  Apache 2.0.
- **Never commit** account IDs, emails, addresses, domains, or findings of a real company. Examples
  use `111111111111`, `203.0.113.0/24`, and `example.com`. `check.sh` refuses any other email or
  account ID, but it cannot know the rest.
- The code and the documentation are in English, and there are no translations for now.

## Add a cloud

Follow the structure of `aws/`, and keep what the main README promises under "What every deployment
guarantees". Read [docs/architecture.md](docs/architecture.md) first: it says what ARTEX needs from
where it runs.

To deploy it from GitHub, do as `aws/bootstrap/github.yaml`: OIDC, with Workload Identity Federation in
Google Cloud or federated credentials in Azure; trust in one repository and its `main` branch; one
identity that reads, to plan, and another to apply, which only the environment with the approval gets.
