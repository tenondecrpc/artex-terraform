# Module: networking

A VPC for ARTEX and nothing else.

## What it guarantees

- No subnet assigns public addresses by itself, and the default security group has no rules.
- VPC flow logs are always on. They are a record of which addresses were tested and when, and it
  does not depend on ARTEX.
- `enable_eks_subnets` adds a private subnet for the nodes, a NAT gateway with a fixed address, and
  two `/28` subnets used only by the EKS control plane.

The inputs are described in `variables.tf`.
