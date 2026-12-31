# Where the Terraform state is

The state is how Terraform remembers what it created. Without any setup it is a file in the folder of
the environment, `aws/environments/dev`. That is enough to try it, and for one person. As soon as
somebody else has to manage it, use an S3 bucket. [GitHub Actions](github-actions.md) has its own, and needs none of this.

The bucket must exist before, with versioning on and public access blocked. Then, in that folder:

1. Copy `backend.tf.example` to `backend.tf`.
2. Run this, and answer yes if there is a state in your folder to move:

   ```bash
   terraform init -migrate-state -backend-config="bucket=<your state bucket>" \
     -backend-config="key=artex/dev.tfstate" -backend-config="region=us-east-1"
   ```

There is one state for everything of an environment, EC2 and EKS. Another environment has another
`key`, such as `artex/stg.tfstate`.

Git ignores `backend.tf` and `terraform.tfvars`.

EC2 and EKS can be in the same account at the same time: their names are `artex-ec2-dev` and
`artex-eks-dev`. One ARTEX tests as many websites as you want, so you do not need another environment
for that.
