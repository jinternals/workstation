# Kubernetes Cluster with Vagrant + VMware

A fully automated Kubernetes cluster setup using Vagrant. Creates **1 registry node**, **1 master node**, and **3 worker nodes** with 3 GB RAM each.

## Architecture

| Node | Hostname | IP | RAM  | CPUs | Role |
|------|----------|-----|------|------|------|
| Registry | k8s-registry | 192.168.56.20 | 2 GB | 2 | Local Docker Registry |
| Master | k8s-master | 192.168.56.10 | 2 GB | 2 | K8s Control Plane |
| Worker 1 | k8s-worker-1 | 192.168.56.11 | 2 GB | 2 | K8s Worker |
| Worker 2 | k8s-worker-2 | 192.168.56.12 | 2 GB | 2 | K8s Worker |
| Worker 3 | k8s-worker-3 | 192.168.56.13 | 2 GB | 2 | K8s Worker |

**Stack:** Ubuntu 22.04 • Kubernetes v1.29 • containerd • Calico CNI • Docker Registry v2

## Prerequisites

- [Vagrant](https://www.vagrantup.com/downloads) (>= 2.3)
- **VMware Desktop** (Fusion / Workstation) + Vagrant plugin:
  ```bash
  vagrant plugin install vagrant-vmware-desktop
  ```
  _Or_ **VirtualBox** (>= 7.0) — works as a fallback provider without any plugin.

## Quick Start

```bash
# Clone / navigate to this directory
cd k8s-cluster

# Bring up the entire cluster (takes ~10-15 minutes)
vagrant up

# If using VirtualBox instead of VMware:
vagrant up --provider=virtualbox

# Verify the cluster directly from your Mac (the kubeconfig is automatically exported!)
kubectl --kubeconfig ~/Installed/k8s/vagrant/config get nodes
```

Expected output:
```
NAME           STATUS   ROLES           AGE   VERSION
k8s-master     Ready    control-plane   5m    v1.29.x
k8s-worker-1   Ready    <none>          3m    v1.29.x
k8s-worker-2   Ready    <none>          3m    v1.29.x
k8s-worker-3   Ready    <none>          3m    v1.29.x
```

## Using the Local Registry

The registry runs at `registry.local:5000`. All K8s nodes are pre-configured to pull from it without TLS.

### Push an image to the local registry

**Option A: Push from Mac Host (Docker Desktop)**
Add `"host.docker.internal:5001"` to the `insecure-registries` in your Docker Desktop UI, restart it, and push:
```bash
docker tag myapp:latest host.docker.internal:5001/myapp:latest
docker push host.docker.internal:5001/myapp:latest
```

**Option B: Push from inside the Registry VM**
```bash
vagrant ssh k8s-registry
docker tag myapp:latest registry.local:5000/myapp:latest
docker push registry.local:5000/myapp:latest
```

### Use it in Kubernetes manifests

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 2
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      containers:
      - name: myapp
        image: registry.local:5000/myapp:latest   # ← local registry
        ports:
        - containerPort: 8080
```

### List images in the registry

```bash
curl http://registry.local:5000/v2/_catalog
```

> **Note:** Public images from Docker Hub, GCR, etc. continue to work as-is. You only use the `registry.local:5000/` prefix for your local images.

## Common Operations

```bash
# SSH into the master node
vagrant ssh k8s-master

# SSH into the registry node
vagrant ssh k8s-registry

# SSH into a specific worker
vagrant ssh k8s-worker-2

# Check cluster status from master
vagrant ssh k8s-master -c "kubectl get nodes -o wide"
vagrant ssh k8s-master -c "kubectl get pods -A"

# Stop all VMs (preserves state)
vagrant halt

# Restart all VMs
vagrant up

# Destroy the entire cluster
vagrant destroy -f
```

## Troubleshooting

**Nodes stuck in `NotReady`:**
```bash
# SSH into master and check Calico pods
vagrant ssh k8s-master -c "kubectl get pods -n kube-system"
```
Wait a few minutes for Calico to fully initialize.

**Worker failed to join:**
```bash
# Re-run provisioning on the worker
vagrant provision k8s-worker-1
```

**Registry not reachable from K8s nodes:**
```bash
# From any k8s node, test connectivity
vagrant ssh k8s-master -c "curl http://registry.local:5000/v2/_catalog"
```

**Recreate the cluster from scratch:**
```bash
vagrant destroy -f
rm -f join-command.sh
vagrant up
```