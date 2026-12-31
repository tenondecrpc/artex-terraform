# ARTEX on EC2

One instance with Docker Compose. Before you start, read
[Before the first test](../../../README.md#before-the-first-test).

## Deploy

You need Terraform 1.12 or later, the AWS CLI, and its
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html).

```bash
cp terraform.tfvars.example terraform.tfvars   # set the account, the Region, and the environment
terraform init
terraform apply
```

Terraform finishes before ARTEX does: the instance still has to download about 2 GB of images. To
follow it, open a shell with the `shell_command` output and run:

```bash
sudo tail -f /var/log/cloud-init-output.log
```

It ends with `ARTEX <version> is ready`.

## First login

1. In that shell, read the one-time setup token:

   ```bash
   cd /opt/artex/app && sudo docker compose logs artex | grep "Setup token"
   ```

2. On your computer, run the `console_command` output and leave it open.
3. Go to <http://localhost:8787>, enter the token, and choose a password.
4. In **System → LLM**, add your provider and its API key.

## Stop it between tests

A stopped instance costs only its disks and its address:

```bash
aws ec2 stop-instances --instance-ids <instance ID>
aws ec2 start-instances --instance-ids <instance ID>
```

ARTEX starts again with the instance. The ID is in the `shell_command` output.

## Upgrade ARTEX

An upgrade changes the database in a way that cannot be undone, so take a snapshot first:

1. Stop the running tasks in the console, and then the instance.
2. `aws ec2 create-snapshot --volume-id <data_volume_id output> --description "Before the upgrade"`
3. Set `artex_release` in `terraform.tfvars` with the new version and
   [the commit of its tag](https://github.com/BaaRai/ARTEX/tags).
4. `terraform apply`. The plan **replaces the instance** and the attachment of the volume, and must
   not replace `aws_ebs_volume.data`.

## Remove everything

```bash
terraform destroy
```

By default this leaves a snapshot of the data volume, with all the findings, which is billed until
you delete it. To leave nothing, set `keep_final_snapshot = false` and run `terraform apply` before
the `destroy`.

## If something fails

| Symptom | What to do |
| --- | --- |
| `console_command` says that the target is not connected | The instance takes a couple of minutes to register after it starts |
| The console does not open | Look at the end of `/var/log/cloud-init-output.log` |
| ARTEX restarts again and again | `cd /opt/artex/app && sudo docker compose logs --tail=120 artex` |
