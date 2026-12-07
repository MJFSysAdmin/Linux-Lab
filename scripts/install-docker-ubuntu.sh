#!/usr/bin/env bash
# Install Docker Engine + Compose plugin from Docker's official apt repository (Ubuntu 22.04 - 26.04).
# Follows https://docs.docker.com/engine/install/ubuntu/ . Run with sudo.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run with sudo." >&2; exit 1; }

# Unofficial packages that conflict with the official ones (only removed if present)
old=$(dpkg --get-selections docker.io docker-compose docker-compose-v2 docker-doc podman-docker containerd runc 2>/dev/null | cut -f1 || true)
if [[ -n $old ]]; then
  echo "Removing conflicting packages: $old"
  apt-get remove -y $old
fi

apt-get update
apt-get install -y ca-certificates curl
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

cat > /etc/apt/sources.list.d/docker.sources << EOT
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOT

apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker
docker --version
docker compose version
echo "Docker installed. Use 'sudo docker ...' (the user is NOT added to the docker group on purpose)."
