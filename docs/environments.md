# Environments and state

One ARTEX tests as many websites as you want, so most companies only need `dev`, the default. EC2 and
EKS can be in the same account at the same time: their names are `artex-ec2-dev` and `artex-eks-dev`.

A second copy of ARTEX, such as one to try an upgrade, is the same deployment with another
`environment`, another variables file, and another state. Never use one state for two environments: Terraform would replace the first with the
second.

## Where the state is

Without any setup it is a file in your folder. That is enough to try a deployment, and for one
person. As soon as somebody else has to manage it, use an S3 bucket.

The bucket must exist before, with versioning on and public access blocked. Then, in the folder of
the deployment:

1. Copy `backend.tf.example` to `backend.tf`.
2. Write one file for each environment, such as `dev.tfbackend`:

   ```hcl
   bucket = "<your state bucket>"
   key    = "artex/ec2/dev.tfstate"
   region = "us-east-1"
   ```

   The `key` is different for every environment and every deployment. The two parts of EKS are two
   deployments: `artex/eks-cluster/dev.tfstate` and `artex/eks-app/dev.tfstate`.

Git ignores `backend.tf`, `*.tfbackend`, and `*.tfvars`.

[GitHub Actions](github-actions.md) needs none of this: it has its own bucket, with the same keys.

## Move between environments

```bash
terraform init -reconfigure -backend-config=dev.tfbackend
terraform apply -var-file=dev.tfvars

terraform init -reconfigure -backend-config=prod.tfbackend
terraform apply -var-file=prod.tfvars
```

`-reconfigure` changes to the other state and copies nothing. Run both lines together, every time: a
plan that wants to destroy or rename everything means that the state is of another environment.

To move a state that is still in your folder to the bucket, run
`terraform init -migrate-state -backend-config=dev.tfbackend` once.

If each environment has its own AWS account, `aws_account_id` in its variables file stops Terraform
from touching the wrong one.
