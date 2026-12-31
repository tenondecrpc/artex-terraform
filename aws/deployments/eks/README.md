# ARTEX on EKS

A cluster with one node, and ARTEX in it with its own Helm chart. Before you start, read
[Before the first test](../../../README.md#before-the-first-test).

There are two parts, each with its own state: [`cluster`](cluster) and [`app`](app).

## Deploy

From GitHub, with nothing installed, see [the guide of GitHub Actions](../../../docs/github-actions.md).
From your computer, you need Terraform 1.12 or later, git, the AWS CLI, and `kubectl`.

1. The cluster, which takes about 15 minutes:

   ```bash
   cd cluster
   cp terraform.tfvars.example terraform.tfvars   # set the account, the environment, and admin_cidrs
   terraform init
   terraform apply
   ```

2. ARTEX, with the `cluster_name` output of the first part:

   ```bash
   cd ../app
   cp terraform.tfvars.example terraform.tfvars   # set the account and cluster_name
   terraform init
   terraform apply
   ```

Only who creates the cluster can enter it. To add others, put their IAM roles in `admin_role_arns`.

## First login

1. Run the `kubeconfig_command` output of `cluster`.
2. Run the `setup_token_command` output of `app`, which shows the one-time setup token.
3. Run its `console_command` output and leave it open.
4. Go to <http://localhost:8787>, enter the token, and choose a password.
5. In **System → LLM**, add your provider and its API key.

## Upgrade ARTEX

The chart and the images have to be of the same release, so the version is not a variable. In
`app/main.tf`, change the commit in the `source` of `artex_chart` and `local.artex_version`
together, and run `terraform init` and `terraform apply`.

Before that, stop the running tasks and
[back up the database and the keys](https://github.com/BaaRai/ARTEX/blob/main/deploy/helm/artex/README.md#back-up-and-restore):
an upgrade changes the database in a way that cannot be undone.

## Remove everything

In this order. The first command **deletes the database, the evidence, and the keys**: export what
you want to keep before.

```bash
cd app && terraform destroy
kubectl get pv              # wait until it lists no volume of the artex namespace
cd ../cluster && terraform destroy
```

If the cluster goes first, its volumes stay in the account and are billed.

## If something fails

| Symptom | What to do |
| --- | --- |
| Terraform or `kubectl` cannot reach the cluster | Your public address changed: update `admin_cidrs` and apply `cluster` |
| `terraform apply` of `app` ends with a timeout | `kubectl -n artex get pods,events`. The release is rolled back, so look while it runs |
| Every task fails with `network path ... not in effect` | The network policies are not enforced: `kubectl -n kube-system get pods -l k8s-app=aws-node` must show two containers ready in each pod |
| Terraform does not find the chart | Run `terraform init`. With `TF_DATA_DIR` set, the chart is in another folder: unset it |
