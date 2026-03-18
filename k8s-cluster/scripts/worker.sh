#!/bin/bash
#
# worker.sh — Runs on WORKER nodes only
# Joins the Kubernetes cluster using the token from the master
#

set -euo pipefail

echo "=========================================="
echo " [worker.sh] Joining Kubernetes cluster..."
echo "=========================================="

# ─── Wait for the join command from master ───────────────────────────────
JOIN_CMD="/vagrant/join-command.sh"
MAX_WAIT=120
WAITED=0

echo "Waiting for join command from master node..."
while [ ! -f "${JOIN_CMD}" ]; do
  if [ ${WAITED} -ge ${MAX_WAIT} ]; then
    echo "ERROR: Timed out waiting for ${JOIN_CMD} after ${MAX_WAIT}s"
    echo "Make sure the master node has been provisioned first."
    exit 1
  fi
  sleep 5
  WAITED=$((WAITED + 5))
  echo "  ...waiting (${WAITED}s / ${MAX_WAIT}s)"
done

echo "Join command found!"
if [ -f "/etc/kubernetes/kubelet.conf" ]; then
  echo "Node is already joined to the cluster. Skipping..."
else
  echo "Executing join command..."
  bash "${JOIN_CMD}"
fi

echo "=========================================="
echo " [worker.sh] Successfully joined the cluster!"
echo "=========================================="
