#!/usr/bin/env bash
# What .github/workflows/deploy.yml runs. An environment is a folder of aws/environments.
# Usage:
#   deploy.sh check <action> <environment>  says what is missing or wrong
#   deploy.sh plan <environment>            saves a plan, and shows it
#   deploy.sh plan-destroy <environment>    the same, to remove everything
#   deploy.sh apply <environment>           applies the plan of this same run
#   deploy.sh close                         leaves only admin_cidrs in the API of the
#                                           cluster, if this job opened it to its machine
set -euo pipefail
cd "$(dirname "$0")/.."

summary="${GITHUB_STEP_SUMMARY:-/dev/null}"
# GitHub shows it in the page of the run, and not only in its log.
fail() {
  echo "::error::$*" >&2
  exit 1
}

# Anybody can read the runs of a public repository, and Terraform writes the account and
# the public addresses in many places. The private ranges stay: the code has them too.
redact() {
  perl -pe 'BEGIN { $| = 1 }
    s/\Q$ENV{AWS_ACCOUNT_ID}\E/[account]/g;
    s/(?<![\d.])(?!0\.0\.0\.0|10\.|127\.|169\.254\.|172\.(?:1[6-9]|2\d|3[01])\.|192\.168\.)(?:\d{1,3}\.){3}\d{1,3}(?!\d|\.\d)/[address]/g;
    s/\bec2-\d+-\d+-\d+-\d+\b/[address]/g'
}

check() {
  local action="$1" environment="$2" variable approvers
  [ "${GITHUB_REF:-}" = refs/heads/main ] || fail "Start it from main: AWS trusts no other branch"
  for variable in AWS_ACCOUNT_ID AWS_REGION STATE_BUCKET; do
    [ -z "${!variable:-}" ] || continue
    {
      echo "What docs/github-actions.md asks for:"
      echo
      echo "- GitHubRepository: \`${REPOSITORY_WITH_IDS:-}\`"
      echo "- GitHubAdmins, for whoever started this run: \`${GITHUB_ACTOR_ID:-}\`"
    } >>"$summary"
    fail "$variable is not in this repository. The summary has what you need to create the access: see docs/github-actions.md"
  done
  # GitHub creates an environment that does not exist, and nobody has to approve it.
  approvers="$(gh api "repos/${GITHUB_REPOSITORY:-}/environments/aws" \
    --jq '[.protection_rules[] | select(.type == "required_reviewers") | .reviewers[]] | length' 2>/dev/null)" || approvers=0
  [ "$approvers" -gt 0 ] ||
    fail "The environment aws of this repository has no required reviewers, so a plan would be applied without your approval: see docs/github-actions.md"
  case "$action" in
    plan | plan-destroy) ;;
    *) fail "The action is plan or plan-destroy" ;;
  esac
  [ -e "aws/environments/$environment/versions.tf" ] || fail "There is no environment $environment in aws/environments"
}

action="${1:-}"
if [ "$action" = check ]; then
  check "${2:-}" "${3:-}"
  exit
fi

# What this job opened, and what has to stay when it closes it.
opened="${RUNNER_TEMP:?}/opened.json"

# set_cidrs <cluster> <JSON list>: the only addresses that the API of the cluster answers to.
set_cidrs() {
  local cluster="$1" wanted current update status
  wanted="$(jq -c 'unique' <<<"$2")"
  aws eks wait cluster-active --name "$cluster"
  current="$(aws eks describe-cluster --name "$cluster" --query cluster.resourcesVpcConfig.publicAccessCidrs --output json | jq -c 'unique')"
  [ "$current" != "$wanted" ] || return 0
  update="$(aws eks update-cluster-config --name "$cluster" --query update.id --output text \
    --resources-vpc-config "publicAccessCidrs=$(jq -r 'join(",")' <<<"$wanted")")"
  for _ in $(seq 90); do
    status="$(aws eks describe-update --name "$cluster" --update-id "$update" --query update.status --output text)"
    case "$status" in
      Successful) return 0 ;;
      InProgress) sleep "${POLL_SECONDS:-10}" ;;
      *) break ;;
    esac
  done
  fail "The addresses of the API of $cluster did not change: $status"
}

if [ "$action" = close ]; then
  [ -e "$opened" ] || exit 0
  cluster="$(jq -r .cluster "$opened")"
  if ! status="$(aws eks describe-cluster --name "$cluster" --query cluster.status --output text 2>&1)"; then
    grep -q ResourceNotFoundException <<<"$status" || fail "$(redact <<<"$status")"
    echo "$cluster is gone, and its API with it"
    exit
  fi
  set_cidrs "$cluster" "$(jq -c .admin_cidrs "$opened")"
  echo "The API of $cluster answers only to admin_cidrs"
  exit
fi

: "${AWS_ACCOUNT_ID:?}" "${AWS_REGION:?}" "${STATE_BUCKET:?}" "${GITHUB_SHA:?}" "${GITHUB_RUN_ID:?}"
environment="${2:?}"
root="aws/environments/$environment"
# In the bucket, and not in GitHub, where anybody could download it.
saved="s3://$STATE_BUCKET/plans/$GITHUB_SHA-$GITHUB_RUN_ID.tfplan"

# What it writes is for everybody to read.
tf() {
  terraform -chdir="$root" "$@" 2>&1 | redact
}

# planned <options of jq>: reads the plan that is in the folder.
planned() {
  terraform -chdir="$root" show -json saved.tfplan | jq "$@"
}
# What the plan destroys or replaces, by its address.
destroyed() {
  # shellcheck disable=SC2016 # The backticks are of Markdown.
  planned -r '.resource_changes[]? | select(.change.actions | index("delete")) | "- `\(.address)`"'
}
# changes <module>: says true if the plan changes something of it.
changes() {
  # shellcheck disable=SC2016 # The variable is of jq.
  planned --arg prefix "module.$1[" '[.resource_changes[]? | select(.address | startswith($prefix)) | .change.actions - ["no-op", "read"]] | any(. != [])'
}
show() {
  printf '```\n'
  tf show -no-color saved.tfplan
  printf '```\n'
}

# Lets this machine reach the API of the cluster, which answers only to admin_cidrs. A
# machine of GitHub has another address each time.
open() {
  local cluster admin_cidrs mine endpoint
  cluster="$(planned -r '[.prior_state | .. | objects | select(.type? == "aws_eks_cluster") | .values.name] | first')"
  admin_cidrs="$(planned -c .variables.admin_cidrs.value)"
  mine="$(curl -fsS4 --retry 3 https://checkip.amazonaws.com)/32"
  # Before it opens anything: close has to work also if the rest breaks.
  jq -n --arg cluster "$cluster" --argjson admin_cidrs "$admin_cidrs" '$ARGS.named' >"$opened"
  set_cidrs "$cluster" "$(jq -c --arg mine "$mine" '. + [$mine]' <<<"$admin_cidrs")"
  # Without this, the plan would take this machine out again.
  export TF_VAR_temporary_cidrs="[\"$mine\"]"
  # Any answer will do, also one that asks for credentials.
  endpoint="$(aws eks describe-cluster --name "$cluster" --query cluster.endpoint --output text)"
  curl -sk -o /dev/null --max-time 10 --retry 30 --retry-delay 5 --retry-all-errors "$endpoint/livez" ||
    fail "The API of $cluster does not answer to this machine"
}

# The role of a plan cannot write the state, so it cannot lock it either.
plan() {
  tf plan -input=false -lock=false -no-color -out=saved.tfplan "$@"
}

# What AWS can keep when everything is removed, which is billed until somebody deletes it.
leftovers() {
  local project
  project="$(planned -r .variables.project_name.value)"
  {
    aws ec2 describe-volumes --query 'Volumes[].VolumeId' --output text \
      --filters Name=tag:kubernetes.io/created-for/pvc/namespace,Values=artex
    aws ec2 describe-snapshots --query 'Snapshots[].SnapshotId' --output text \
      --owner-ids self --filters "Name=tag:project,Values=$project"
    aws logs describe-log-groups --query 'logGroups[].logGroupName' --output text \
      --log-group-name-prefix "/aws/eks/$project-eks-$environment/"
  } | tr -s '[:space:]' '\n' | sed '/^$/d; s/^/- /'
}

# Each of these takes with it what ARTEX found, or the password of its database.
refuse_to_lose_data() {
  local lost
  lost="$(destroyed)"
  if grep -qE 'aws_ebs_volume\.data|aws_eks_cluster\.|helm_release\.|kubernetes_' <<<"$lost"; then
    {
      echo "## The plan was refused"
      echo
      echo "$lost"
    } >>"$summary"
    fail "The plan destroys something that holds the data of ARTEX. It was not saved"
  fi
}

# The values of the plan, also to apply it: terraform init downloads the chart of the version
# of ARTEX that they say.
values="$root/github.auto.tfvars"
if [ "$action" = apply ]; then
  if ! aws s3 cp --only-show-errors "$saved" "$root/saved.tfplan" || ! aws s3 cp --only-show-errors "$saved.tfvars" "$values"; then
    fail "The plan of this run is gone: it was applied already, or a week has passed. Plan again"
  fi
else
  printf '%s\n' "${TFVARS:-}" >"$values"
fi
cp "$root/backend.tf.example" "$root/backend.tf"
tf init -input=false -lockfile=readonly -no-color \
  -backend-config="bucket=$STATE_BUCKET" \
  -backend-config="key=artex/$environment.tfstate" \
  -backend-config="region=$AWS_REGION"

case "$action" in
  plan | plan-destroy)
    export TF_VAR_aws_account_id="$AWS_ACCOUNT_ID" TF_VAR_region="$AWS_REGION"
    export TF_VAR_permissions_boundary_arn="arn:aws:iam::$AWS_ACCOUNT_ID:policy/artex-boundary"
    # The next plans read what is inside the cluster with this role.
    export TF_VAR_viewer_role_arns="[\"arn:aws:iam::$AWS_ACCOUNT_ID:role/artex-github-plan-role\"]"

    rest=""
    if [ "$action" = plan-destroy ]; then
      # It does not ask the cluster yet: only what is inside it needs its API.
      plan -destroy -refresh=false >/dev/null
      inside="$(changes eks_app)"
      [ "$inside" = false ] || open
      plan -destroy
    else
      # First, everything but what is inside the cluster, whose API does not answer to this
      # machine yet, or does not exist.
      plan -target=module.networking -target=module.ec2 -target=module.eks
      refuse_to_lose_data
      # In variables, because a test hides the errors of what it runs.
      eks="$(planned .variables.eks_enabled.value)"
      nobody="$(planned '.variables.admin_role_arns.value == []')"
      cluster_changes="$(changes eks)"
      if [ "$eks" = false ]; then
        plan
      elif [ "$nobody" = true ]; then
        # GitHub creates the cluster, so without this nobody else could enter it.
        fail "Write admin_role_arns in the secret TFVARS_$environment: see docs/github-actions.md"
      elif [ "$cluster_changes" = true ]; then
        rest="**What is inside the cluster is not in this plan.** After you apply it, start \`Deploy\` again for the rest."
      else
        open
        plan
      fi
      refuse_to_lose_data
    fi
    lost="$(destroyed)"
    {
      echo "## $action of $environment: $(planned -r '[(.variables | select(.ec2_enabled.value) | "EC2"), (.variables | select(.eks_enabled.value) | "EKS")] | join(" and ")')"
      echo
      echo "**Only a plan: nothing has changed in AWS.**"
      echo
      [ -z "$rest" ] || printf '%s\n\n' "$rest"
      [ -z "$lost" ] || printf '**It destroys or replaces:**\n\n%s\n\n' "$lost"
      show
    } >>"$summary"
    applyable="$(planned .applyable)"
    if [ "$applyable" != true ]; then
      echo "**There is nothing to apply.**" | tee -a "$summary"
      exit
    fi
    aws s3 cp --only-show-errors "$values" "$saved.tfvars"
    aws s3 cp --only-show-errors "$root/saved.tfplan" "$saved"
    echo "saved=true" >>"${GITHUB_OUTPUT:-/dev/null}"
    printf '\n**To apply this plan, approve it in this same page: Review deployments.** It counts for a week.\n' >>"$summary"
    ;;
  apply)
    {
      echo "## Applying the plan of $environment"
      echo
      show
    } >>"$summary"
    inside="$(changes eks_app)"
    [ "$inside" = false ] || open
    lost="$(destroyed)"
    tf apply -input=false -no-color saved.tfplan
    aws s3 rm --only-show-errors "$saved"
    aws s3 rm --only-show-errors "$saved.tfvars"
    if grep -q 'aws_vpc\.' <<<"$lost"; then
      left="$(leftovers)"
      [ -z "$left" ] || printf '\n**Still in the account, and billed. Delete what you do not need:**\n\n%s\n' "$left" | tee -a "$summary"
    fi
    {
      printf '\n**Applied.** What comes next is in docs/ec2.md and docs/eks.md.\n\n```\n'
      tf output -no-color
      printf '```\n'
    } >>"$summary"
    ;;
  *) fail "Usage: see the first lines of scripts/deploy.sh" ;;
esac
