# ARTEX on EKS

A cluster with one node, and ARTEX in it with its own Helm chart. Before you start, read
[Before the first test](../README.md#before-the-first-test).

## Deploy

From GitHub, with nothing installed, see [the guide of GitHub Actions](github-actions.md). From your
computer, you need Terraform 1.15 or later, git, the AWS CLI, and `kubectl`.

```bash
cd aws/environments/dev
cp terraform.tfvars.example terraform.tfvars   # set the account, the Region, eks_enabled, and admin_cidrs
terraform init
terraform apply
```

Set `eks_enabled = true`, and `ec2_enabled = false` if you do not want EC2 too. Terraform creates the
cluster, which takes about 15 minutes, and then installs ARTEX in it.

Only who creates the cluster can enter it. To add others, put their IAM roles in `admin_role_arns`.

## First login

1. Run the `eks_kubeconfig_command` output.
2. Run the `eks_setup_token_command` output, which shows the one-time setup token.
3. Run the `eks_console_command` output and leave it open.
4. Go to <http://localhost:8787>, enter the token, and choose a password.
5. In **System → LLM**, add your provider and its API key.

## Upgrade ARTEX

An upgrade changes the database in a way that cannot be undone, so back it up first:

1. Stop the running tasks, and
   [back up the database and the keys](https://github.com/BaaRai/ARTEX/blob/main/deploy/helm/artex/README.md#back-up-and-restore).
2. Set `artex_version` in `terraform.tfvars` to [the new version](https://github.com/BaaRai/ARTEX/releases).
3. `terraform init`, which downloads the chart of that version, and `terraform apply`.

## Remove everything

This **deletes the database, the evidence, and the keys**: export what you want to keep before.

```bash
terraform destroy
```

Terraform removes ARTEX first, waits three minutes for the cluster to delete its volumes, and then
removes the cluster. AWS can still leave two things behind: a volume, or the log group of the cluster,
which EKS creates again if it had logs left to write. This shows them, and nothing if all is gone:

```bash
aws ec2 describe-volumes --filters Name=tag:kubernetes.io/created-for/pvc/namespace,Values=artex --query "Volumes[].VolumeId"
aws logs describe-log-groups --log-group-name-prefix /aws/eks/artex-eks-dev/ --query "logGroups[].logGroupName"
```

`aws ec2 delete-volume --volume-id <ID>` and `aws logs delete-log-group --log-group-name <name>` delete
them.

If you also have EC2, and want to keep it, run
`terraform destroy -target=module.eks_app -target=module.eks -target='module.networking["eks"]'`, and
**after that** set `eks_enabled = false`. The other way around, Terraform no longer knows how to
enter the cluster, and stops with an error.

## If something fails

| Symptom | What to do |
| --- | --- |
| Terraform or `kubectl` cannot reach the cluster | Your public address changed: update `admin_cidrs` and run `terraform apply -target=module.eks`, which does not need to enter the cluster |
| `terraform apply` ends with a timeout in `helm_release` | `kubectl -n artex get pods,events`. The release is rolled back, so look while it runs |
| Every task fails with `network path ... not in effect` | The network policies are not enforced: `kubectl -n kube-system get pods -l k8s-app=aws-node` must show two containers ready in each pod |
| Terraform does not find the chart | Run `terraform init`. With `TF_DATA_DIR` set, the chart is in another folder: unset it |
