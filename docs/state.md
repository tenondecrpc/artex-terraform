# Where the Terraform state is

The state is how Terraform remembers what it created. Without any setup it is a file in the folder of
the deployment. That is enough to try it, and for one person. As soon as somebody else has to manage
it, use an S3 bucket. [GitHub Actions](github-actions.md) has its own, and needs none of this.

The bucket must exist before, with versioning on and public access blocked. Then, in the folder of
the deployment:

1. Copy `backend.tf.example` to `backend.tf`.
2. Run this, and answer yes if there is a state in your folder to move:

   ```bash
   terraform init -migrate-state -backend-config="bucket=<your state bucket>" \
     -backend-config="key=artex/ec2.tfstate" -backend-config="region=us-east-1"
   ```

The `key` is different for every deployment. The two parts of EKS are two deployments:
`artex/eks-cluster.tfstate` and `artex/eks-app.tfstate`.

Git ignores `backend.tf` and `*.tfvars`.

EC2 and EKS can be in the same account at the same time: their names are `artex-ec2-dev` and
`artex-eks-dev`. The `dev` comes from [`aws/settings.yaml`](../aws/settings.yaml), one file for all of
them. One ARTEX tests as many websites as you want, so you do not need another environment.
