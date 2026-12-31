# Architecture

## What ARTEX needs

ARTEX is four pieces: the **panel** (console, API, and agents), **PostgreSQL**, the **runner**, and,
for every task, a pair of containers that the runner creates: a **worker**, where the tools run, and
an **egress proxy**, the only way out of the worker, which enforces the scope of the task.

That pair decides where ARTEX can run. The runner needs something that creates containers and
isolates their network on demand: the Docker engine, or the Kubernetes API with a network that
enforces NetworkPolicy.

## One environment, one state

`aws/environments/dev` is one Terraform root. `ec2_enabled` and `eks_enabled` say what it has.
They share the modules, the state, and the file with the values, and nothing in AWS: each has its own
VPC and its own names. [Another environment](../CONTRIBUTING.md#add-an-environment) is another folder,
with its own state.

## One version of ARTEX

`artex_version` is one value for the images, the Compose file of EC2, and the chart of EKS, so they
cannot differ. It is in the variables, and not in Parameter Store, because `terraform init` downloads
the chart before Terraform can read anything from AWS. This way a new version is also a plan that
somebody reads.

## EC2

```mermaid
flowchart LR
  person([You]) -- Session Manager --> panel
  subgraph vpc[VPC]
    subgraph instance[EC2 instance, no inbound rules]
      panel[panel] --> db[(PostgreSQL)]
      panel --> runner[runner]
      runner -. creates .-> worker
      worker[worker] --> proxy[egress proxy]
    end
    instance --- volume[(Encrypted data volume)]
  end
  proxy -- fixed address --> sites([Tested sites])
  panel -- fixed address --> llm([LLM provider])
```

The instance is disposable and its data is not. The database, the evidence, the keys, and the
secrets are on a volume of their own, and the public address belongs to a network interface of its
own. An upgrade replaces the instance and keeps both.

The instance is in a public subnet because that costs less than a NAT gateway. Its security group
has no inbound rules, so a public subnet opens nothing.

## EKS

```mermaid
flowchart LR
  person([You]) -- kubectl, from admin_cidrs --> api[EKS control plane]
  subgraph vpc[VPC]
    api
    subgraph node[Private subnet, one node]
      panel[panel] --> db[(PostgreSQL)]
      panel --> runner[runner]
      runner -- creates pods --> api
      worker[worker pod] --> proxy[egress proxy pod]
    end
    nat[NAT gateway]
  end
  proxy --> nat -- fixed address --> sites([Tested sites])
```

- **The cluster and ARTEX are in one state, with everything else.** One `terraform apply` creates both.
  The price is that every plan has to reach the API of the cluster, to read what is inside. When it
  cannot, because your address changed, a plan of `module.eks` alone still works:
  [how to do it](eks.md#if-something-fails).
- **The control plane has two `/28` subnets of its own.** The policies of ARTEX name the addresses of
  the Kubernetes API, and AWS can change them. This way they are always in a known range.
- **The network policies are the ones of the Amazon VPC CNI**, with no other add-on. It shares rules
  between pods of a node whose names are equal up to the last hyphen. The runner names its pods
  `artex-<w or p>-<hash of the task>-<generation>`, so two tasks never share them. Check it again
  when the version of ARTEX changes.
- **A task cannot test anything in the VPC of the cluster.** The policies close that whole range, to
  protect the node and the API. Keep the sites in another VPC.

## Why not ECS

- **On Fargate it cannot work.** Containers have
  [no access to the container runtime of the host](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/fargate-security-considerations.html),
  so the runner could not create the pair of each task. ARTEX can run without the runner
  (`ARTEX_SANDBOX=off`), but then the tools run in the panel itself, beside its keys, and no proxy
  enforces the scope. For a tool that attacks, that is not acceptable.
- **On EC2 instances it would be fragile.** The runner could use the Docker socket of the instance,
  but the panel and the proxies must also share a Docker network, and ECS does not attach its tasks
  to networks that it did not create. ARTEX does not support that combination, and ECS would neither
  see nor clean up the containers of the tasks. The EC2 deployment is the same machine without those
  problems.

If ARTEX publishes a backend for ECS, this decision changes.

## Private sites

The targets of a task are reached from the VPC of ARTEX. For a site without a public address, connect
that VPC with the one of the site, by peering or Transit Gateway, and add its range to the scope of
the task. Choose a `vpc_cidr` that does not overlap. This repository does not create that connection.
