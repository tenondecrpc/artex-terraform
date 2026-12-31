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

- **`environments/` is what people run, and `modules/` is what the environments share.** An environment
  only calls modules, with one file for each part, and has one state. A module configures no provider.
- **Every resource is named `<project_name>-<deployment>-<environment>-<what it is>`**, such as
  `artex-ec2-dev-instance-role`, so that EC2, EKS, and every environment fit in one account.
- **No links in git, and no script to deploy from a computer.** They do not work the same on every
  system.
- **What must always hold is not an option.** No inbound access, encryption, and the isolation of the
  tasks are fixed in the modules and covered by a test.
- **No secret goes through Terraform**, unless it is ephemeral and write-only.
- **No access key of any cloud, anywhere.** GitHub enters with OIDC, and people with their own
  sign-in. `check.sh` refuses the keys, any secret of GitHub that is not there only to be hidden in
  the logs, and a workflow that enters a cloud without a person who starts it.
- **Versions are fixed**: ARTEX by a full version, the actions of GitHub by commit, and the providers
  by the lock file of each environment.
- **A finding of Trivy is fixed.** If it does not apply, `#trivy:ignore:<ID>` goes with a comment that
  says why.
- **Do not copy code of ARTEX here.** Its license is AGPL-3.0, and the one of this repository is
  Apache 2.0.
- **Never commit** account IDs, emails, addresses, domains, or findings of a real company. Examples
  use `111111111111`, `203.0.113.0/24`, and `example.com`. `check.sh` refuses any other email or
  account ID, but it cannot know the rest.
- The code and the documentation are in English, and there are no translations for now.

## Add an environment

`dev` is the only one, and for most companies it is enough: one ARTEX tests as many websites as you
want. To add `stg`:

1. Copy what git has of `dev`. Not the folder itself, which can have your values and your state:

   ```bash
   mkdir aws/environments/stg
   git archive HEAD:aws/environments/dev | tar -x -C aws/environments/stg
   ```

2. Change `dev` to `stg` in the `default` of `environment`, in `variables.tf`, in
   `terraform.tfvars.example`, and in `README.md`. Terraform refuses an `environment` that is not the
   name of its folder, so a copy cannot touch what `dev` has.
3. For GitHub Actions, add `stg` to the `options` of `environment` in `.github/workflows/deploy.yml`,
   and create the secret `TFVARS_STG`.

The stack of `aws/bootstrap/github.yaml` needs no change in the same account and Region: its
permissions and its bucket are for the whole project. That also means that whoever can deploy `dev` can
deploy `stg`. An environment that has to be apart, such as `prod`, goes better in an account of its own:
create the same stack there, and give `deploy.yml` one `AWS_ACCOUNT_ID` and one `STATE_BUCKET` for each
environment, as it does with `TFVARS`.

`check.sh`, Dependabot, and the state in S3 find the new folder on their own. Each environment has its
own `artex_version`, so an upgrade can go to `dev` first. `dev` is disposable: in an environment that is
not, change the `default` of `keep_final_snapshot` to `true`.

## Add a cloud

Follow the structure of `aws/`, and keep what the main README promises under "What every deployment
guarantees". Read [docs/architecture.md](docs/architecture.md) first: it says what ARTEX needs from
where it runs.

To deploy it from GitHub, do as `aws/bootstrap/github.yaml`: OIDC, with Workload Identity Federation in
Google Cloud or federated credentials in Azure; trust in one repository and its `main` branch; one
identity that reads, to plan, and another to apply, which only the environment with the approval gets.
