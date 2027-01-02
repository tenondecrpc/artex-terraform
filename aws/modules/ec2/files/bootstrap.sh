# shellcheck shell=bash
# First boot of the instance. Terraform puts the shebang, ARTEX_VERSION, and
# DATA_VOLUME_ID before this file.
#
# It also runs on the instance that replaces another one: what is already on the
# data volume is kept, and only the release of ARTEX changes.
set -euo pipefail
: "${ARTEX_VERSION:?}" "${DATA_VOLUME_ID:?}"

# People enter through Session Manager. Without SSH, there is one service less that
# a container could reach on its host.
systemctl mask --now ssh.socket ssh.service

root=/opt/artex
app=$root/app

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -yq ca-certificates curl git openssl xfsprogs

# Terraform attaches the volume once the instance runs, so it can come later.
device="/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_${DATA_VOLUME_ID/-/}"
for _ in $(seq 120); do
  [ ! -e "$device" ] || break
  sleep 5
done
[ -e "$device" ] || {
  echo "The data volume $DATA_VOLUME_ID did not appear"
  exit 1
}

# blkid answers 2 for an empty disk, but also for one that it cannot read. So the
# disk is read first, and only one that is readable and empty is formatted.
head -c 1M "$device" >/dev/null
status=0
blkid -p "$device" || status=$?
case $status in
  0) ;;
  2) mkfs.xfs "$device" ;;
  *)
    echo "Cannot tell what is on the data volume (blkid: $status)"
    exit 1
    ;;
esac

mkdir -p "$root"
grep -q " $root " /etc/fstab ||
  echo "UUID=$(blkid -s UUID -o value "$device") $root xfs defaults,nofail 0 2" >>/etc/fstab
systemctl daemon-reload
mountpoint -q "$root" || mount "$root"

# The volumes of Docker, such as the one of the database, live on the data volume,
# and Docker does not start without it.
mkdir -p /etc/docker /etc/systemd/system/docker.service.d
echo "{\"data-root\": \"$root/docker\"}" >/etc/docker/daemon.json
printf '[Unit]\nRequiresMountsFor=%s\n' "$root" >/etc/systemd/system/docker.service.d/artex.conf

curl -fsSL --retry 5 https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable" \
  >/etc/apt/sources.list.d/docker.list
apt-get update -q
apt-get install -yq docker-ce docker-ce-cli containerd.io docker-compose-plugin

[ -d "$app/.git" ] || {
  git init -q "$app"
  git -C "$app" remote add origin https://github.com/BaaRai/ARTEX.git
}
git -C "$app" fetch -q --depth 1 origin "refs/tags/v$ARTEX_VERSION"
git -C "$app" checkout -q --force --detach FETCH_HEAD
cd "$app"

# The secrets are born here and never leave: they are not in the Terraform state.
if [ ! -f .env ]; then
  (
    umask 077
    cat >.env.new <<EOF
COMPOSE_PROJECT_NAME=artex
COMPOSE_FILE=docker-compose.ghcr.yml
POSTGRES_PASSWORD=$(openssl rand -hex 24)
ARTEX_RUNNER_TOKEN=$(openssl rand -hex 32)
EOF
  )
  mv .env.new .env
fi
sed -i '/^ARTEX_IMAGE_TAG=/d' .env
# With the v, as the release: a version with a fourth number has no image without it.
echo "ARTEX_IMAGE_TAG=v$ARTEX_VERSION" >>.env

# The profile adds the two images that the runner starts for each task.
docker compose --profile build-only pull -q
# A new instance finds the containers of the one before on the data volume, but not their
# layers, which Docker keeps on the disk of the system: they cannot start, so all are made
# again. What they store is in volumes, and stays.
docker compose up -d --force-recreate

for _ in $(seq 60); do
  if curl -fsS http://127.0.0.1:8787/api/health; then
    echo
    echo "ARTEX $ARTEX_VERSION is ready"
    exit 0
  fi
  sleep 5
done
echo "ARTEX does not answer. See: cd $app && sudo docker compose logs"
exit 1
