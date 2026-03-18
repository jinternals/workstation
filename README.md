# Workstation

This repository contains a fully automated local Kubernetes cluster setup using Vagrant and a sample application to verify deployment workflows.

## Directory Structure

* `/k8s-cluster`: Contains the Vagrant environment for provisioning a Kubernetes cluster (1 Master, 3 Workers) and a dedicated Docker Registry node.
* `/sample-app`: A simple Node.js application with deployment manifests to test the local registry and Kubernetes cluster.

---

## 🏗️ Kubernetes Cluster (`/k8s-cluster`)

The cluster is built using Vagrant and provisions VMs on your local machine.

### Features
- **Master Node**: Pre-configured with `kubeadm` and Calico CNI. API server exposed securely on `127.0.0.1:6443`.
- **Worker Nodes**: Three workers automatically joined to the cluster.
- **Local Registry**: A dedicated registry node (`registry.local:5000`) functioning as a private pull location for the cluster. Port-forwarded to your Mac host as `127.0.0.1:5001`.
- **Automated Kubeconfig**: Vagrant handles securely generating and exporting the `kubectl` config directly to `~/Installed/k8s/vagrant/config` on your Mac automatically.

### Getting Started

1. Navigate to the cluster directory:
   ```bash
   cd k8s-cluster
   ```
2. Provision the cluster:
   ```bash
   vagrant up
   ```
3. Use the automatically exported kubeconfig to connect:
   ```bash
   kubectl --kubeconfig ~/Installed/k8s/vagrant/config get nodes
   ```

*(Note: TLS verify is turned off locally to easily allow `127.0.0.1` routing without custom API server certificates).*

---

## 📦 Sample App (`/sample-app`)

A test application designed to verify that your cluster nodes can successfully pull from the local HTTP registry.

### Deploying the App

You can push the app's Docker image using your Mac Host's Docker Desktop:

1. Allow insecure routing in your **Docker Desktop Settings** -> **Docker Engine**:
   ```json
     "insecure-registries": [
       "localhost:5001",
       "127.0.0.1:5001",
       "host.docker.internal:5001"
     ]
   ```
2. Apply changes and restart Docker Desktop.
3. Build and push the image utilizing the `host.docker.internal` DNS (which routes back to your Mac loopback safely):
   ```bash
   cd sample-app
   docker build -t sample-app:latest .
   docker tag sample-app:latest host.docker.internal:5001/sample-app:latest
   docker push host.docker.internal:5001/sample-app:latest
   ```
4. Deploy to Kubernetes:
   ```bash
   kubectl --kubeconfig ~/Installed/k8s/vagrant/config apply -f k8s-deploy.yaml
   ```

### Verifying the App
The application binds to NodePort `30080`. You can test it by curling any of the active worker nodes:
```bash
vagrant ssh k8s-master -c "curl -s http://k8s-worker-1:30080"
```
