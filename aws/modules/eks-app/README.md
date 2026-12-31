# Module: eks-app

ARTEX in a cluster of the [`eks`](../eks) module, with its own Helm chart.

## What it guarantees

- No task reaches the VPC of the cluster or its services, whatever its scope says.
- A failed install is rolled back, so the runner never stays without its admission policies.
- The database password and the runner token are written once, and are not in the Terraform state.
- The volumes are encrypted. On destroy, Terraform waits for the cluster to delete them, so that none
  stays in the account.

The inputs are described in `variables.tf`.
