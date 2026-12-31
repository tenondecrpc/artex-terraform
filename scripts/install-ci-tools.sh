#!/usr/bin/env bash
# Installs the tools of check.sh on Linux x86_64, for CI: all of them, or only the
# first one with "terraform". The versions are fixed, and every download is checked
# against the checksums of its release.
set -euo pipefail

terraform_version=1.17.3
tflint_version=0.66.0
trivy_version=0.77.0
gitleaks_version=8.30.1
shellcheck_version=0.12.0

directory="$(mktemp -d)"
trap 'rm -rf "$directory"' EXIT
cd "$directory"

# fetch <url of the release> <file> <file with the checksums>
fetch() {
  curl -fsSL --retry 3 -O "$1/$2" -O "$1/$3"
  grep " \*\?$2\$" "$3" | sha256sum --check --strict
}
github=https://github.com

fetch "https://releases.hashicorp.com/terraform/$terraform_version" \
  "terraform_${terraform_version}_linux_amd64.zip" "terraform_${terraform_version}_SHA256SUMS"
if [ "${1:-}" = terraform ]; then
  unzip -qo terraform_*.zip
  install -m 0755 terraform /usr/local/bin/
  exit
fi
fetch "$github/terraform-linters/tflint/releases/download/v$tflint_version" tflint_linux_amd64.zip checksums.txt
fetch "$github/aquasecurity/trivy/releases/download/v$trivy_version" \
  "trivy_${trivy_version}_Linux-64bit.tar.gz" "trivy_${trivy_version}_checksums.txt"
fetch "$github/gitleaks/gitleaks/releases/download/v$gitleaks_version" \
  "gitleaks_${gitleaks_version}_linux_x64.tar.gz" "gitleaks_${gitleaks_version}_checksums.txt"

# ShellCheck publishes no checksums, so its own is here.
shellcheck_file="shellcheck-v$shellcheck_version.linux.x86_64.tar.gz"
curl -fsSL --retry 3 -O "$github/koalaman/shellcheck/releases/download/v$shellcheck_version/$shellcheck_file"
echo "11b3672390576d2dc9d7172d52d51a90f917100b07e0f840a1a96bcc6bc9294e  $shellcheck_file" | sha256sum --check --strict

for archive in *.zip; do unzip -qo "$archive"; done
for archive in *.tar.gz; do tar -xzf "$archive"; done
install -m 0755 terraform tflint trivy gitleaks "shellcheck-v$shellcheck_version/shellcheck" /usr/local/bin/
