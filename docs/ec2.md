# ARTEX on EC2

One instance with Docker Compose. Before you start, read
[Before the first test](../README.md#before-the-first-test).

## Deploy

You need Terraform 1.15 or later, git, the AWS CLI, and its
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html).

```bash
cd aws/environments/dev
cp terraform.tfvars.example terraform.tfvars   # set the account and the Region
terraform init
terraform apply
```

Terraform finishes before ARTEX does: the instance still has to download about 2 GB of images. To
follow it, open a shell with the `ec2_shell_command` output and run:

```bash
sudo tail -f /var/log/cloud-init-output.log
```

It ends with `ARTEX <version> is ready`.

## First login

1. In that shell, read the one-time setup token:

   ```bash
   cd /opt/artex/app && sudo docker compose logs artex | grep "Setup token"
   ```

2. On your computer, run the `ec2_console_command` output and leave it open.
3. Go to <http://localhost:8787>, enter the token, and choose a password.
4. In **System → LLM**, add your provider and its API key.

## Stop it between tests

A stopped instance costs only its disks and its address:

```bash
aws ec2 stop-instances --instance-ids <instance ID>
aws ec2 start-instances --instance-ids <instance ID>
```

ARTEX starts again with the instance. The ID is in the `ec2_shell_command` output.

## Upgrade ARTEX

An upgrade changes the database in a way that cannot be undone, so take a snapshot first:

1. Stop the running tasks in the console, and then the instance.
2. Take the snapshot, with a tag to find it later:

   ```bash
   aws ec2 create-snapshot --volume-id <ec2_data_volume_id output> \
     --description "Before the upgrade" --tag-specifications "ResourceType=snapshot,Tags=[{Key=project,Value=artex}]"
   ```

3. Set `artex_version` in `terraform.tfvars` to [the new version](https://github.com/BaaRai/ARTEX/releases).
4. `terraform init` and `terraform apply`. The plan **replaces the instance** and the attachment of the
   volume, and must not replace `aws_ebs_volume.data`.

## Remove everything

```bash
terraform destroy
```

This **deletes the database, the evidence, and the keys**, with no copy: export what you want to keep
before. To keep a snapshot of the data volume, set `keep_final_snapshot = true` and run
`terraform apply` before the `destroy`. It is billed until you delete it.

The snapshots that you took before an upgrade stay too. This shows them, and
`aws ec2 delete-snapshot --snapshot-id <ID>` deletes each one:

```bash
aws ec2 describe-snapshots --owner-ids self --filters Name=tag:project,Values=artex --query "Snapshots[].SnapshotId"
```

If you also have EKS, and want to keep it, run `terraform destroy -target=module.ec2`, then set
`ec2_enabled = false`, and run `terraform apply`, which removes the network of EC2. **Do not add
`module.networking` to the first one**: Terraform would delete EKS too, with its data.

## If something fails

| Symptom | What to do |
| --- | --- |
| `ec2_console_command` says that the target is not connected | The instance takes a couple of minutes to register after it starts |
| The console does not open | Look at the end of `/var/log/cloud-init-output.log` |
| ARTEX restarts again and again | `cd /opt/artex/app && sudo docker compose logs --tail=120 artex` |
