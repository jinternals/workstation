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
# ─── 6. Install MetalLB ─────────────────────────────────────────────────
echo "[6/6] Installing MetalLB for LoadBalancer support..."
kubectl --kubeconfig=/etc/kubernetes/admin.conf apply -f https://raw.githubusercontent.com/metallb/metallb/v0.14.3/config/manifests/metallb-native.yaml

echo "Waiting for MetalLB pods to be ready..."
sleep 10
kubectl --kubeconfig=/etc/kubernetes/admin.conf wait --namespace metallb-system \
  --for=condition=ready pod --selector=app=metallb --timeout=120s

# The webhook needs a moment to register after pods are ready
sleep 10

cat <<EOF | kubectl --kubeconfig=/etc/kubernetes/admin.conf apply -f -
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: first-pool
  namespace: metallb-system
spec:
  addresses:
  - 192.168.56.100-192.168.56.200
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: example
  namespace: metallb-system
EOF

echo "=========================================="
echo " [master.sh] Master setup complete!"
echo " Join command saved to /vagrant/join-command.sh"
echo "=========================================="
