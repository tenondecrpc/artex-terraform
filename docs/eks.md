# ARTEX on EKS

A cluster with one node, and ARTEX in it with its own Helm chart. Before you start, read
[Before the first test](../README.md#before-the-first-test).

## Deploy

From GitHub, with nothing installed, see [the guide of GitHub Actions](github-actions.md). From your
computer, you need Terraform 1.15 or later, git, `kubectl`, the AWS CLI, and its
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html).

The API of the cluster has no public address, so Terraform creates the cluster first, and then goes
in through [a tunnel](#the-tunnel):

1. Prepare the values. Set `eks_enabled = true`, and `ec2_enabled = false` if you do not want EC2 too:

   ```bash
   cd aws/environments/dev
   cp terraform.tfvars.example terraform.tfvars
   terraform init
   ```

2. Create the cluster and its tunnel, in about 15 minutes:

   ```bash
   terraform apply -target=module.eks
   ```

3. Open the tunnel in another terminal, and leave it open:

   ```bash
   eval "$(terraform output -raw eks_tunnel_command)"
   ```

4. Install ARTEX in the cluster:

   ```bash
   terraform apply
   ```

Only who creates the cluster can enter it. To add others, put their IAM roles in `admin_role_arns`.

## First login

With the tunnel open:

1. Run the `eks_kubeconfig_command` output. It is only needed once in each computer.
2. Run the `eks_setup_token_command` output, which shows the one-time setup token.
3. Run the `eks_console_command` output and leave it open.
4. Go to <http://localhost:8787>, enter the token, and choose a password.
5. In **System → LLM**, add your provider and its API key.

## Every day

You enter with your own IAM role, from your computer. GitHub has no part in this.

1. `aws sso login`, and `export AWS_PROFILE=<your profile>` in each terminal, if it is not the default one.
2. Run the `eks_tunnel_command` output and leave it open.
3. In another terminal, run the `eks_console_command` output and leave it open.
4. Go to <http://localhost:8787>.

`Ctrl+C` in both terminals closes everything.

## The tunnel

The only way in is a small instance in the private network of the cluster. It has no public address
and no inbound rules: Session Manager brings the API of the cluster to port 9443 of your computer, and
only while the command runs. To enter, somebody needs both:

- **Permission to open the tunnel**: `ssm:StartSession` on that instance.
- **Permission in the cluster**: being who created it, or a role in `admin_role_arns`.

Everything goes encrypted from your computer to the cluster, whose certificate is checked: through the
tunnel of another cluster, Terraform and `kubectl` refuse to connect. CloudTrail records who opens it.

**Terraform needs it open too**, to plan, apply, or destroy, except with `-target=module.eks`. Session
Manager closes it after 20 minutes without use: run the command again.

To give the console to a role that does not administer the account, this is all that it needs besides
being in `admin_role_arns`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "ssm:StartSession",
      "Resource": "arn:aws:ec2:<Region>:<account>:instance/*",
      "Condition": {
        "StringEquals": { "ssm:resourceTag/Name": "artex-eks-dev-tunnel" },
        "BoolIfExists": { "ssm:SessionDocumentAccessCheck": "true" }
      }
    },
    {
      "Effect": "Allow",
      "Action": "ssm:StartSession",
      "Resource": "arn:aws:ssm:<Region>::document/AWS-StartPortForwardingSessionToRemoteHost"
    },
    {
      "Effect": "Allow",
      "Action": ["ssm:TerminateSession", "ssmmessages:OpenDataChannel"],
      "Resource": "arn:aws:ssm:*:*:session/*",
      "Condition": { "StringEquals": { "ssm:resourceTag/aws:ssmmessages:session-id": "${aws:userid}" } }
    },
    {
      "Effect": "Allow",
      "Action": "eks:DescribeCluster",
      "Resource": "arn:aws:eks:<Region>:<account>:cluster/artex-eks-dev"
    }
  ]
}
```

## Upgrade ARTEX

An upgrade changes the database in a way that cannot be undone, so back it up first:

1. Stop the running tasks, and
   [back up the database and the keys](https://github.com/BaaRai/ARTEX/blob/main/deploy/helm/artex/README.md#back-up-and-restore).
2. Set `artex_version` in `terraform.tfvars` to [the new version](https://github.com/BaaRai/ARTEX/releases).
3. `terraform init`, which downloads the chart of that version, and, with the tunnel open,
   `terraform apply`.

## Remove everything

This **deletes the database, the evidence, and the keys**: export what you want to keep before. With the
tunnel open:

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

If you also have EC2, and want to keep it, do it in this order:

1. `terraform destroy -target=module.eks_app -target=module.eks`. Read the plan: nothing in it starts
   with `module.ec2`. **Do not add `module.networking`**: Terraform would delete EC2 too, with its data.
2. Set `eks_enabled = false`, and run `terraform apply`, which removes the network of the cluster.

The other way around, Terraform no longer knows how to enter the cluster, and stops with an error.

## If something fails

| Symptom | What to do |
| --- | --- |
| `connection refused` in `localhost:9443` | The tunnel is closed: run the `eks_tunnel_command` output again |
| The tunnel says that the target is not connected | The instance takes a couple of minutes to register after it starts |
| `failed to verify certificate` | The tunnel is the one of another cluster: close it, and open the one of this environment |
| `the server has asked for the client to provide credentials` | Your role is not in `admin_role_arns`, or `AWS_PROFILE` is another one in that terminal |
| `terraform apply` ends with a timeout in `helm_release` | `kubectl -n artex get pods,events`. The release is rolled back, so look while it runs |
| Every task fails with `network path ... not in effect` | The network policies are not enforced: `kubectl -n kube-system get pods -l k8s-app=aws-node` must show two containers ready in each pod |
| Terraform does not find the chart | Run `terraform init`. With `TF_DATA_DIR` set, the chart is in another folder: unset it |
