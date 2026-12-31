# Module: eks

A cluster with one node, sized for ARTEX and nothing else.

## What it guarantees

- NetworkPolicy is enforced by the Amazon VPC CNI. ARTEX isolates every task with one, and refuses
  to run a task when they are not in effect.
- The API of the cluster is reachable only from `admin_cidrs`, which cannot be the whole internet.
- The pods cannot reach the credentials of the node: IMDSv2 with a single hop.
- The Kubernetes secrets are encrypted with a KMS key of the account, and the disks of the node are
  encrypted.
- A pod can create at most 2048 processes.

## Why one node

The volumes of ARTEX are EBS volumes, which are mounted on one node at a time, so the panel, the
runner, and every task run on the same one. For more tasks at once, use a larger
`node_instance_type`, not more nodes.

The inputs are described in `variables.tf`.
