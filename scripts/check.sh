#!/usr/bin/env bash
# Checks the whole repository, here and in CI. It needs no AWS account: the tests
# replace AWS with mocks.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

# A check that does not run must not read as one that passes.
missing=""
for tool in terraform tflint trivy gitleaks shellcheck git; do
  command -v "$tool" >/dev/null || missing="$missing $tool"
done
[ -z "$missing" ] || {
  echo "Not installed:$missing. See CONTRIBUTING.md"
  exit 1
}

logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT

environments="$(find aws/environments -name versions.tf -not -path '*/.terraform/*' -exec dirname {} \; | sort)"
modules="$(find aws/modules -name versions.tf -not -path '*/.terraform/*' -exec dirname {} \; | sort)"

export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$PWD/.terraform-plugin-cache}"
mkdir -p "$TF_PLUGIN_CACHE_DIR"
# init <directory> <more options>
init() {
  local log="$logs/${1//\//-}-init"
  terraform -chdir="$1" init -backend=false -input=false "${@:2}" >"$log" 2>&1 || {
    cat "$log"
    echo "init failed in $1"
    touch "$logs/init.stop"
  }
}
# One after the other: two that write in the plugin cache at once can break it.
for directory in $environments; do
  init "$directory" -lockfile=readonly
done
# The modules commit no lock file. With the one of dev, what they need is already in the
# plugin cache. Nothing writes in it, so they can go at once.
for directory in $modules; do
  cp aws/environments/dev/.terraform.lock.hcl "$directory/"
  init "$directory" &
done
wait
[ ! -e "$logs/init.stop" ] || exit 1
tflint --init >"$logs/init" 2>&1 || {
  cat "$logs/init"
  exit 1
}

run() {
  local name="$1"
  shift
  "$@" >"$logs/$name.log" 2>&1 || touch "$logs/$name.failed"
}

# A workflow can enter a cloud, so all of them follow these rules.
check_access() {
  local file broken=0
  # refuse <why> <options of grep>: prints the lines that break a rule, if any.
  refuse() {
    if git grep --untracked -nIE "${@:2}"; then
      echo "  ^ $1"
      broken=1
    fi
  }
  # These give no access: they are secrets so that GitHub hides them in public logs.
  if git grep --untracked -nIw -e secrets -- .github/workflows |
    sed -E "s/secrets(\.(AWS_ACCOUNT_ID|STATE_BUCKET)|\[format\('TFVARS_\{0\}', inputs\.environment\)\]) //g" |
    grep -w secrets; then
    echo "  ^ GitHub stores nothing that gives access: it enters a cloud with OIDC"
    broken=1
  fi
  refuse "No fixed key of any cloud: GitHub enters with OIDC, and people with their own sign-in" -i \
    -e 'aws[-_](access[-_]key|secret|session[-_]token)|credentials[-_]json|google[-_]credentials|client[-_]secret|creds:' \
    -e 'aws_iam_(user|access_key)|google_service_account_key|azuread_(application|service_principal)_password' \
    -- .github/workflows '*.tf' aws/bootstrap
  if git grep --untracked -nE 'uses:' -- .github/workflows | grep -vE '@[0-9a-f]{40}( |$)'; then
    echo "  ^ Fix it to a commit: a tag can be moved to other code"
    broken=1
  fi
  for file in .github/workflows/*; do
    # What is not in the block of a job reaches all of them.
    if [ "$(awk '/^permissions:/ { on = 1; print; next } on && /^[^ ]/ { exit } on && NF' "$file")" != $'permissions:\n  contents: read' ]; then
      echo "$file: the workflow only gets contents: read, and id-token goes in the job that enters the cloud"
      broken=1
    fi
    if grep -q 'id-token: write' "$file" &&
      [ "$(awk '/^on:/ { on = 1; next } on && /^[^ ]/ { exit } on && /^  [a-z_]+:/ { print $1 }' "$file")" != workflow_dispatch: ]; then
      echo "$file: what enters a cloud is started by hand, and by nothing else"
      broken=1
    fi
  done
  # AWS trusts the workflow by its name.
  grep -qx "name: $(sed -n 's/.*githubusercontent.com:workflow": //p' aws/bootstrap/github.yaml | sort -u)" .github/workflows/deploy.yml || {
    echo "The name of deploy.yml is not the one that aws/bootstrap/github.yaml trusts"
    broken=1
  }
  # What changes AWS waits for an approval, in the environment that AWS trusts.
  [ "$(sed -nE 's/^    environment: ([a-z]+).*/\1/p' .github/workflows/deploy.yml)" = "$(sed -nE 's/.*:environment:([a-z]+)" .*/\1/p' aws/bootstrap/github.yaml)" ] || {
    echo "The environment of deploy.yml is not the one that aws/bootstrap/github.yaml trusts"
    broken=1
  }
  return "$broken"
}

# Only what git could publish: terraform.tfvars and the state have the real account.
check_secrets() {
  local copy="$logs/published" file
  mkdir "$copy"
  git ls-files -z -co --exclude-standard | while IFS= read -r -d '' file; do
    [ ! -f "$file" ] || printf '%s\0' "$file"
  done | tar --null -T - -cf - | tar -x -C "$copy"
  gitleaks dir --no-banner --redact --verbose --config .gitleaks.toml "$copy"
}

# Not -recursive: how somebody writes their own terraform.tfvars does not matter.
check_format() {
  find aws -name .terraform -prune -o -type f \( -name '*.tf' -o -name '*.tftest.hcl' \) -print0 |
    xargs -0 terraform fmt -check -diff
}
run fmt check_format &
run shellcheck shellcheck scripts/*.sh aws/modules/ec2/files/*.sh &
run access check_access &
run secrets check_secrets &
run secrets-in-history gitleaks git --no-banner --redact --verbose . &
run tflint tflint --recursive --config="$PWD/.tflint.hcl" &
run trivy trivy config --quiet --exit-code 1 --severity HIGH,CRITICAL --skip-dirs '**/.terraform' . &
for directory in $environments $modules; do
  name="${directory//\//-}"
  (
    run "$name-validate" terraform -chdir="$directory" validate -no-color
    run "$name-test" terraform -chdir="$directory" test -no-color
  ) &
done
wait

for failed in "$logs"/*.failed; do
  [ -e "$failed" ] || break
  echo "== $(basename "$failed" .failed)"
  cat "${failed%.failed}.log"
done
grep -h '^Success!.*passed' "$logs"/*-test.log
! ls "$logs"/*.failed >/dev/null 2>&1 || {
  echo "The repository does not pass"
  exit 1
}
echo "The repository passes"
