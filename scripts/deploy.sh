#!/usr/bin/env bash
# What .github/workflows/deploy.yml runs. A deployment is ec2, eks-cluster, or eks-app.
# Usage:
#   deploy.sh check <action> <deployment> <environment>
#                                                   says what is missing or wrong
#   deploy.sh plan <deployment> <environment>       saves a plan, and shows it
#   deploy.sh plan-destroy <deployment> <environment>
#                                                   the same, to remove everything
#   deploy.sh apply <deployment> <environment>      applies the plan of this same run
#   deploy.sh open|close eks-app <environment>      lets this machine reach the API of
#                                                   the cluster, or only admin_cidrs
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
  local action="$1" deployment="$2" environment="$3" variable approvers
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
  case "$deployment" in
    ec2 | eks-cluster | eks-app) ;;
    *) fail "The deployment is ec2, eks-cluster, or eks-app" ;;
  esac
  [[ "$environment" =~ ^[a-z][a-z0-9]{1,9}$ ]] ||
    fail "The environment has 2 to 10 lowercase letters or digits, and starts with a letter"
  case "$action" in
    plan | plan-destroy) ;;
    *) fail "The action is plan or plan-destroy" ;;
  esac
}

action="${1:-}"
if [ "$action" = check ]; then
  check "${2:-}" "${3:-}" "${4:-}"
  exit
fi
deployment="${2:-}"
environment="${3:-}"
: "${AWS_ACCOUNT_ID:?}" "${AWS_REGION:?}" "${STATE_BUCKET:?}"

directory="aws/deployments/${deployment/-//}"
states="s3://$STATE_BUCKET/artex"
cluster="artex-eks-$environment"

# from_state <deployment> <jq filter>: reads the state of another deployment.
from_state() {
  aws s3 cp --only-show-errors "$states/$1/$environment.tfstate" - | jq -ce "$2"
}

# set_cidrs <JSON list>: the only addresses that the API of the cluster answers to.
set_cidrs() {
  local wanted current update status
  wanted="$(jq -c 'unique' <<<"$1")"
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

case "$action" in
  open | close)
    # From the state, and not from the cluster: what a run that broke left open goes too.
    admin_cidrs="$(from_state eks-cluster .outputs.admin_cidrs.value)" ||
      fail "There is no cluster in $environment. Deploy eks-cluster first, from here"
    if [ "$action" = close ]; then
      set_cidrs "$admin_cidrs"
      echo "The API of $cluster answers only to admin_cidrs"
      exit
    fi
    mine="$(curl -fsS4 --retry 3 https://checkip.amazonaws.com)"
    set_cidrs "$(jq -c --arg mine "$mine/32" '. + [$mine]' <<<"$admin_cidrs")"
    # Any answer will do, also one that asks for credentials.
    endpoint="$(aws eks describe-cluster --name "$cluster" --query cluster.endpoint --output text)"
    curl -sk -o /dev/null --max-time 10 --retry 30 --retry-delay 5 --retry-all-errors "$endpoint/livez" ||
      fail "The API of $cluster does not answer to this machine"
    exit
    ;;
esac

: "${GITHUB_SHA:?}" "${GITHUB_RUN_ID:?}"
# In the bucket, and not in GitHub, where anybody could download it.
saved="s3://$STATE_BUCKET/plans/$deployment/$environment/$GITHUB_SHA-$GITHUB_RUN_ID.tfplan"

# What it writes is for everybody to read.
tf() {
  terraform -chdir="$directory" "$@" 2>&1 | redact
}

cp "$directory/backend.tf.example" "$directory/backend.tf"
tf init -input=false -lockfile=readonly -no-color \
  -backend-config="bucket=$STATE_BUCKET" \
  -backend-config="key=artex/$deployment/$environment.tfstate" \
  -backend-config="region=$AWS_REGION"

show() {
  printf '```\n'
  tf show -no-color saved.tfplan
  printf '```\n'
}
# What the plan destroys or replaces, by its address.
destroyed() {
  terraform -chdir="$directory" show -json saved.tfplan |
    jq -r '.resource_changes[]? | select(.change.actions | index("delete")) | "- `\(.address)`"'
}

case "$action" in
  plan | plan-destroy)
    export TF_VAR_aws_account_id="$AWS_ACCOUNT_ID" TF_VAR_region="$AWS_REGION" TF_VAR_environment="$environment"
    export TF_VAR_cluster_name="$cluster"
    export TF_VAR_permissions_boundary_arn="arn:aws:iam::$AWS_ACCOUNT_ID:policy/artex-boundary"
    # The next plans of eks-app read the cluster with this role.
    export TF_VAR_viewer_role_arns="[\"arn:aws:iam::$AWS_ACCOUNT_ID:role/artex-github-plan-role\"]"
    printf '%s\n' "${TFVARS:-}" >"$directory/github.auto.tfvars"

    # GitHub creates the cluster, so without this nobody else could enter it.
    if [ "$deployment $action" = "eks-cluster plan" ] && ! grep -q '^ *admin_role_arns' <<<"${TFVARS:-}"; then
      fail "Write admin_role_arns, and admin_cidrs, in the secret TFVARS_$(tr '[:lower:]' '[:upper:]' <<<"$environment"): see docs/github-actions.md"
    fi
    # Without the cluster, nothing would delete the volumes, and they would be billed.
    if [ "$deployment $action" = "eks-cluster plan-destroy" ] &&
      [ "$(from_state eks-app '.resources | length' 2>/dev/null || echo 0)" != 0 ]; then
      fail "ARTEX is still in the cluster. Remove eks-app first"
    fi

    mode=()
    [ "$action" = plan ] || mode=(-destroy)
    # The role of a plan cannot write the state, so it cannot lock it either.
    tf plan -input=false -lock=false -no-color -out=saved.tfplan ${mode[@]+"${mode[@]}"}
    lost="$(destroyed)"
    {
      echo "## $action of $deployment in $environment"
      echo
      echo "**Only a plan: nothing has changed in AWS.**"
      echo
      [ -z "$lost" ] || printf '**It destroys or replaces:**\n\n%s\n\n' "$lost"
      show
    } >>"$summary"
    # Each of these takes with it what ARTEX found, or the password of its database.
    if [ "$action" = plan ] && grep -qE 'aws_ebs_volume\.data|aws_eks_cluster\.|helm_release\.|kubernetes_' <<<"$lost"; then
      fail "The plan replaces something that holds the data of ARTEX. It was not saved"
    fi
    if [ "$(terraform -chdir="$directory" show -json saved.tfplan | jq .applyable)" != true ]; then
      echo "**There is nothing to apply.**" | tee -a "$summary"
      exit
    fi
    aws s3 cp --only-show-errors "$directory/saved.tfplan" "$saved"
    echo "saved=true" >>"${GITHUB_OUTPUT:-/dev/null}"
    printf '\n**To apply this plan, approve it in this same page: Review deployments.** It counts for a week.\n' >>"$summary"
    ;;
  apply)
    aws s3 cp --only-show-errors "$saved" "$directory/saved.tfplan" ||
      fail "The plan of this run is gone: it was applied already, or a week has passed. Plan again"
    {
      echo "## Applying the plan of $deployment in $environment"
      echo
      show
    } >>"$summary"
    tf apply -input=false -no-color saved.tfplan
    aws s3 rm --only-show-errors "$saved"
    if [ "$deployment" = eks-app ] && grep -q kubernetes_namespace <<<"$(destroyed)"; then
      # The cluster deletes the volumes on its own, a little later.
      KUBECONFIG="$(mktemp)"
      export KUBECONFIG
      aws eks update-kubeconfig --name "$cluster" >/dev/null
      for _ in $(seq 60); do
        volumes="$(kubectl get pv -o name)"
        [ -n "$volumes" ] || break
        sleep "${POLL_SECONDS:-10}"
      done
      [ -z "$volumes" ] || fail "These volumes are still in the cluster. Do not remove it until they are gone: $volumes"
    fi
    {
      printf '\n**Applied.** What comes next is in the README of aws/deployments/%s.\n\n```\n' "${deployment%%-*}"
      tf output -no-color
      printf '```\n'
    } >>"$summary"
    ;;
  *) fail "Usage: see the first lines of scripts/deploy.sh" ;;
esac
