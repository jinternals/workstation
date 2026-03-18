#!/bin/bash
#
# master.sh — Runs on the MASTER node only
# Initializes the Kubernetes control plane and installs Calico CNI
#

set -euo pipefail

MASTER_IP="192.168.56.10"
POD_CIDR="10.244.0.0/16"

echo "=========================================="
echo " [master.sh] Initializing Kubernetes master..."
echo "=========================================="

# ─── 1. Initialize the control plane ────────────────────────────────────
echo "[1/4] Running kubeadm init..."
if [ -f "/etc/kubernetes/admin.conf" ]; then
  echo "Kubernetes control plane is already initialized. Skipping..."
else
  kubeadm init \
    --apiserver-advertise-address="${MASTER_IP}" \
    --pod-network-cidr="${POD_CIDR}" \
    --node-name="k8s-master" \
    --ignore-preflight-errors=NumCPU
fi

# ─── 2. Configure kubectl for the vagrant user ──────────────────────────
echo "[2/4] Setting up kubeconfig for vagrant user..."
mkdir -p /home/vagrant/.kube
cp /etc/kubernetes/admin.conf /home/vagrant/.kube/config
chown -R vagrant:vagrant /home/vagrant/.kube

# Also set up for root (useful for provisioning)
export KUBECONFIG=/etc/kubernetes/admin.conf

# ─── 3. Install Calico CNI ──────────────────────────────────────────────
echo "[3/4] Installing Calico CNI..."
kubectl --kubeconfig=/etc/kubernetes/admin.conf \
  apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/calico.yaml

# ─── 4. Generate join command for workers ────────────────────────────────
echo "[4/4] Generating join command for worker nodes..."
kubeadm token create --print-join-command > /vagrant/join-command.sh
chmod +x /vagrant/join-command.sh

# ─── 5. Export kubeconfig for host ───────────────────────────────────────
echo "[5/5] Exporting modified kubeconfig for host..."
cp /etc/kubernetes/admin.conf /vagrant/kubeconfig
sed -i 's/192.168.56.10/127.0.0.1/g' /vagrant/kubeconfig
sed -i 's/certificate-authority-data:.*/insecure-skip-tls-verify: true/g' /vagrant/kubeconfig
echo "=========================================="
echo " [master.sh] Master setup complete!"
echo " Join command saved to /vagrant/join-command.sh"
echo "=========================================="
