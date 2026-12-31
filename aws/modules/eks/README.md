# Module: eks

A cluster with one node, sized for ARTEX and nothing else.

## What it guarantees

- NetworkPolicy is enforced by the Amazon VPC CNI. ARTEX isolates every task with one, and refuses
  to run a task when they are not in effect.
- The API of the cluster has no public address. The only way in from outside the VPC is `tunnel.tf`: an
  instance without inbound rules that forwards a port with Session Manager.
- The pods cannot reach the credentials of the node: IMDSv2 with a single hop.
- The Kubernetes secrets are encrypted by EKS, with a key of AWS, and the disks of the node are
  encrypted.
- A pod can create at most 2048 processes.

## Why one node

The volumes of ARTEX are EBS volumes, which are mounted on one node at a time, so the panel, the
runner, and every task run on the same one. For more tasks at once, use a larger
`node_instance_type`, not more nodes.

The inputs are described in `variables.tf`.
