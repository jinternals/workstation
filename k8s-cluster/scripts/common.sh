#!/bin/bash
#
# common.sh — Runs on ALL nodes (master + workers)
# Installs containerd, kubeadm, kubelet, kubectl
#

set -euo pipefail

echo "=========================================="
echo " [common.sh] Starting common setup..."
echo "=========================================="

# ─── 1. Disable Swap ────────────────────────────────────────────────────
echo "[1/7] Disabling swap..."
swapoff -a
sed -i '/swap/d' /etc/fstab

# ─── 2. Configure /etc/hosts ────────────────────────────────────────────
echo "[2/7] Configuring /etc/hosts..."
cat >> /etc/hosts <<EOF
192.168.56.10  k8s-master
192.168.56.11  k8s-worker-1
192.168.56.12  k8s-worker-2
192.168.56.13  k8s-worker-3
192.168.56.20  registry.local
EOF

# ─── 3. Load Kernel Modules ─────────────────────────────────────────────
echo "[3/7] Loading required kernel modules..."
cat > /etc/modules-load.d/k8s.conf <<EOF
overlay
br_netfilter
EOF

modprobe overlay
modprobe br_netfilter

# ─── 4. Set Sysctl Parameters ───────────────────────────────────────────
echo "[4/7] Setting sysctl parameters for Kubernetes networking..."
cat > /etc/sysctl.d/k8s.conf <<EOF
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF

sysctl --system

# ─── 5. Install containerd ──────────────────────────────────────────────
echo "[5/7] Installing containerd..."
apt-get update -qq
apt-get install -y -qq \
  apt-transport-https \
  ca-certificates \
  curl \
  gnupg \
  lsb-release

# Add Docker's official GPG key and repo (for containerd)
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
  gpg --dearmor --batch --yes -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list

apt-get update -qq
apt-get install -y -qq containerd.io

# ─── 6. Configure containerd ────────────────────────────────────────────
echo "[6/7] Configuring containerd with systemd cgroup driver..."
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml

# Enable SystemdCgroup
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml

# ─── Configure local registry as insecure (HTTP) mirror ──────────────
# This allows containerd to pull from registry.local:5000 without TLS.
# Public registries (docker.io, gcr.io, etc.) continue to work normally.
mkdir -p /etc/containerd/certs.d/registry.local:5000
cat > /etc/containerd/certs.d/registry.local:5000/hosts.toml <<EOF
server = "http://registry.local:5000"

[host."http://registry.local:5000"]
  capabilities = ["pull", "resolve", "push"]
  skip_verify = true
EOF

# Also configure crictl / containerd config for insecure registry
# Append the registry mirror config to containerd config
cat >> /etc/containerd/config.toml <<EOF

[plugins."io.containerd.grpc.v1.cri".registry]
  [plugins."io.containerd.grpc.v1.cri".registry.mirrors]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."registry.local:5000"]
      endpoint = ["http://registry.local:5000"]
  [plugins."io.containerd.grpc.v1.cri".registry.configs]
    [plugins."io.containerd.grpc.v1.cri".registry.configs."registry.local:5000".tls]
      insecure_skip_verify = true
EOF

systemctl restart containerd
systemctl enable containerd

# ─── 7. Install kubeadm, kubelet, kubectl ───────────────────────────────
echo "[7/7] Installing kubeadm, kubelet, kubectl (v1.29)..."
KUBE_VERSION="1.29"

curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${KUBE_VERSION}/deb/Release.key" | \
  gpg --dearmor --batch --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo \
  "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] \
  https://pkgs.k8s.io/core:/stable:/v${KUBE_VERSION}/deb/ /" > \
  /etc/apt/sources.list.d/kubernetes.list

apt-get update -qq
apt-get install -y -qq kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl

systemctl enable kubelet

echo "=========================================="
echo " [common.sh] Common setup complete!"
echo "=========================================="
