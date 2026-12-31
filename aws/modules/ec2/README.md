# Module: ec2

One instance that runs ARTEX with the Docker Compose file of its release.

## What it guarantees

- No inbound rule at all. People enter through AWS Systems Manager Session Manager, and the console
  listens only on `127.0.0.1` of the instance. SSH is turned off.
- The instance role allows Session Manager and nothing else.
- The containers cannot reach the credentials of the instance: IMDSv2 with a single hop.
- ARTEX comes from a fixed commit, and its images from a fixed version, 0.7.3 or later.
- The database password and the runner token are generated on the instance. They are not in the
  Terraform state or in the user data.
- The database, the evidence, and the keys are on a volume of their own, encrypted. Replacing the
  instance, which is how ARTEX is upgraded, keeps them and the public address.

`files/bootstrap.sh` is what runs on the first boot. The inputs are described in `variables.tf`.
