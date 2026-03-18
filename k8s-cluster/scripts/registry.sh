#!/bin/bash
#
# registry.sh — Runs on the REGISTRY node only
# Sets up a private Docker registry accessible at registry.local:5000
#

set -euo pipefail

REGISTRY_IP="192.168.56.20"

echo "=========================================="
echo " [registry.sh] Setting up Docker Registry..."
echo "=========================================="

# ─── 1. Install Docker ──────────────────────────────────────────────────
echo "[1/4] Installing Docker..."
apt-get update -qq
apt-get install -y -qq \
  apt-transport-https \
  ca-certificates \
  curl \
  gnupg \
  lsb-release

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
  gpg --dearmor --batch --yes -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list

apt-get update -qq
apt-get install -y -qq docker-ce docker-ce-cli containerd.io

systemctl enable docker
systemctl start docker

# Add vagrant user to docker group
usermod -aG docker vagrant

# ─── 2. Configure /etc/hosts ────────────────────────────────────────────
echo "[2/4] Configuring /etc/hosts..."
cat >> /etc/hosts <<EOF
192.168.56.10  k8s-master
192.168.56.11  k8s-worker-1
192.168.56.12  k8s-worker-2
192.168.56.13  k8s-worker-3
192.168.56.20  registry.local
EOF

# ─── 3. Create Registry Data Directory ──────────────────────────────────
echo "[3/4] Creating registry storage directory..."
mkdir -p /var/lib/registry

# ─── 4. Run Docker Registry Container ───────────────────────────────────
echo "[4/4] Starting Docker Registry on port 5000..."
docker rm -f registry || true
docker run -d \
  --name registry \
  --restart=always \
  -p 5000:5000 \
  -v /var/lib/registry:/var/lib/registry \
  -e REGISTRY_STORAGE_DELETE_ENABLED=true \
  registry:2

echo "=========================================="
echo " [registry.sh] Registry is running!"
echo " Push images to: registry.local:5000/<image>:<tag>"
echo ""
echo " Usage from any K8s node:"
echo "   docker tag myapp:latest registry.local:5000/myapp:latest"
echo "   docker push registry.local:5000/myapp:latest"
echo ""
echo " In K8s manifests use:"
echo "   image: registry.local:5000/myapp:latest"
echo "=========================================="
