# Deploy from GitHub Actions, without access keys

GitHub can deploy everything that this repository has for AWS: [EC2](ec2.md), [EKS](eks.md), or both.
It enters AWS with OIDC: for each run, GitHub signs a token that says which repository, workflow, and
person it is, and AWS exchanges it for credentials that last one hour. There is no access key to
store, rotate, or lose.

It is optional. Without this setup, GitHub only checks the code.

| Workflow | Starts with | What it does | Access to AWS |
| --- | --- | --- | --- |
| `Check` | A pull request, or a push to `main` | `scripts/check.sh` | None |
| `Deploy ARTEX`, first part | By hand, on `main`, by the people you name | Plans, and shows the plan | `artex-github-plan-role`, which reads |
| `Deploy ARTEX`, second part | **Your approval of that plan** | Applies that same plan | `artex-github-deploy-role` |

## Set it up

You need to administer the AWS account. Use one that is only for ARTEX.

1. **Have a public repository**: this one, or a fork. GitHub only has the approval button in public
   repositories, or in private ones with its Enterprise plan. Without it, `Deploy ARTEX` refuses to run.

2. **Create the button.** In your repository, **Settings → Environments → New environment**, with the
   name `aws`. Turn on **Required reviewers**, add yourself, and save. If nobody else reviews, leave
   **Prevent self-review** off.

3. **Start `Deploy ARTEX` once**, in the **Actions** tab. It stops before it enters AWS, and its summary has
   the two values that the next step asks for: your repository and your user, with their IDs. AWS
   compares the IDs because a name can be given to somebody else.

4. **Create the access in AWS**, in the Region where ARTEX will be. In the console, open
   CloudFormation and create a stack named `artex-github` with
   [`aws/bootstrap/github.yaml`](../aws/bootstrap/github.yaml). Or, in AWS CloudShell or after
   `aws sso login`:

   ```bash
   aws cloudformation deploy --stack-name artex-github \
     --template-file aws/bootstrap/github.yaml --capabilities CAPABILITY_NAMED_IAM \
     --parameter-overrides GitHubRepository=<owner@ID/name@ID> GitHubAdmins=<ID>,<ID>
   aws cloudformation describe-stacks --stack-name artex-github --query 'Stacks[0].Outputs' --output table
   ```

   If the account has the identity provider of GitHub already, add `GitHubProvider=existing`. If you
   change `project_name`, add it too, such as `ProjectName=security`, and put it in `TFVARS_DEV` below.

   **If your stack is from when the workflow was named `Deploy`, update it** with the file of now. Until
   then `Deploy ARTEX` cannot enter AWS, and the old runs still can: somebody who only writes to the
   repository could run one again, and make it run a command of theirs. After the update AWS refuses
   the old runs, also the ones that wait for an approval: start a new one.

5. **Make GitHub say how a run started, and from which file.** AWS only trusts `deploy.yml`, started by
   hand, and the token of GitHub does not say so in what AWS compares until you set it. Whoever
   administers the repository does it once, with the [GitHub CLI](https://cli.github.com):

   ```bash
   gh api --method PUT repos/<owner>/<name>/actions/oidc/customization/sub \
     -F use_default=false -F use_immutable_subject=true \
     -f 'include_claim_keys[]=repo' -f 'include_claim_keys[]=context' \
     -f 'include_claim_keys[]=event_name' -f 'include_claim_keys[]=workflow_ref'
   ```

   The order counts. Without this, or with a stack from before this step, AWS refuses every run: if you
   have that stack, update it with step 4 too. It changes the token of every workflow of the repository,
   so if another one enters a cloud, change what that cloud trusts.

6. **Copy the outputs of the stack** to **Settings → Secrets and variables → Actions**. The secrets
   give no access to anything: they are secrets so that GitHub hides them in the logs.

   | Name | Kind | Output |
   | --- | --- | --- |
   | `AWS_ACCOUNT_ID` | Secret | `AccountId` |
   | `STATE_BUCKET` | Secret | `StateBucket` |
   | `AWS_REGION` | Variable | `Region` |

7. **For EKS, or to change a value** of
   [`terraform.tfvars.example`](../aws/environments/dev/terraform.tfvars.example), create one more
   secret, `TFVARS_DEV`, with the same lines that `terraform.tfvars` would have, and without the
   account and the Region. Without it, GitHub deploys EC2. EKS needs these:

   ```hcl
   eks_enabled     = true
   ec2_enabled     = false                                              # true, to have both
   admin_role_arns = ["arn:aws:iam::111111111111:role/platform-admin"]  # who enters, besides GitHub
   ```

   If you enter with `aws sso login`, this shows the ARN of your role:
   `aws iam list-roles --path-prefix /aws-reserved/sso.amazonaws.com/ --query 'Roles[].Arn'`

## Use it

1. Start `Deploy ARTEX` with the action `plan`. What it deploys is what `ec2_enabled` and
   `eks_enabled` say: only EC2, unless `TFVARS_DEV` says something else.
2. Read the plan in the summary of the run. It says first which commit it is, and what it destroys or
   replaces.
3. In that same page, **Review deployments → Approve and deploy** applies that plan, and not a new
   one. **Reject** leaves AWS as it is.

A plan waits for a week. While it waits, the next run waits too, so reject what you will not
apply. If there is nothing to change, nothing asks for your approval.

**The first time, EKS takes two runs**: one creates the cluster, and the other installs ARTEX in it. The
same happens later with a plan that changes the cluster. The summary says when something is left for
the next run.

EKS cannot change the roles of a cluster that exists, and the ones that GitHub uses come from the stack.
If the cluster was created from a computer, or with a stack that did not have them yet, `Deploy ARTEX` refuses
the plan, because it would replace the cluster. Remove it first, from where it was created and before you
update the stack.

To change the version of ARTEX, change the `default` of `artex_version` in
[`variables.tf`](../aws/environments/dev/variables.tf), also from the page of GitHub, and start
`Deploy ARTEX`. Read first how to upgrade in the guide of [EC2](ec2.md#upgrade-artex) or
[EKS](eks.md#upgrade-artex). A version in `TFVARS_DEV` wins over that one.

To remove everything, use `plan-destroy`. It keeps no copy of the data, unless `keep_final_snapshot` was
on, and its summary says if AWS left something behind. A `plan` that destroys or replaces what holds the data of
ARTEX is refused, because every finding is there. That includes turning off `ec2_enabled` or
`eks_enabled`: to remove only one of the two, do it [from your computer](state.md), with the steps of
its guide.

To open the console of ARTEX, follow the first login of [EC2](ec2.md#first-login) or
[EKS](eks.md#first-login) from your computer, after `aws sso login`. The commands that it asks for are
in the summary of the run. The address that the targets see is hidden there, and this shows it:

```bash
aws s3 cp s3://<StateBucket>/artex/dev.tfstate - | jq -r .outputs.ec2_egress_ip.value
```

In EKS, it is `.outputs.eks_egress_ip.value`.

If you delete the stack `artex-github`, its bucket stays, because without the state Terraform forgets
what it created. The name is taken from then on, so to create the stack again, first remove everything
that you deployed, and then empty and delete that bucket.

## What anybody can see

The runs of a public repository are public. `Deploy ARTEX` hides the account, every public address, and
the unique IDs of IAM, because AWS turns the one of a role into the account. It keeps the plans in your
bucket, not in GitHub. The rest can be read: that you run ARTEX, when you deploy it, its size, and the
names and the other IDs of its resources. None of that opens a way in, but it does
tell a company that somebody may be testing it. If you cannot show that, deploy from your computer.

## What GitHub can do in your account

- **It changes nothing without your approval.** AWS gives the role that applies only to
  a job in the environment `aws`. Whoever administers the repository can take the reviewers out of
  that environment, so be careful with who does.
- **It cannot add an inbound rule to the group of the EC2 instance**, whatever the plan says: only to the
  group that EKS makes for a cluster. That stops a mistake, and not somebody who takes the role over, who
  could put the instance in the group of a cluster, or its disk in another instance.
- **It cannot give the API of a cluster a public address**: AWS refuses it, whatever the plan says.
- **It enters the cluster through [the same tunnel](eks.md#the-tunnel) as people**, with its own role, and
  only while it plans or applies what is inside: installing ARTEX and upgrading it happens in there. Its
  roles can forward a port, and cannot open a shell in any instance. Your daily use of ARTEX does not go
  through GitHub.
- **To plan what is inside the cluster, it reads everything in the cluster**, its secrets too.
- **It cannot create users or access keys**, or make itself an administrator. The roles that it
  creates have a ceiling, `artex-boundary`, that it cannot change. The ones of a cluster come from the
  stack: it hands them to EKS, and cannot create them, change them, or enter as them.
- **It only changes and deletes what has the tag `project = artex`**, or a name that starts with
  `artex-`, or with your `project_name`, with two exceptions: it can detach any network interface, and it
  can remove the rules of any security group, or put that tag on it. It cannot delete snapshots.
- **It can create instances, networks, and clusters** in that Region, and what runs in a cluster has
  the policies of AWS that EKS needs, which reach the volumes and network interfaces of the whole
  account. That is the worst that somebody who takes it over can do outside ARTEX, and one more reason
  to use an account of its own.

**Whoever writes to `main` decides what the next run does**, also when somebody else starts it. Give
write access only to people who may deploy, and read what changed before you approve. Whoever writes to
the repository can also change its secrets, or run again what you started. That can change what a plan
says, but not make a run execute a command of theirs, or apply another plan than the one you approved.
