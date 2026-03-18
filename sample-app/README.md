# Sample App — Local Registry Test

A minimal Node.js app to verify that your local Docker registry and K8s cluster work together.

## Step-by-Step

### 1. Build & push from the registry node

```bash
cd /path/to/k8s-cluster
vagrant ssh k8s-registry
```

Inside the registry VM:
```bash
cd /vagrant/../sample-app
docker build -t registry.local:5000/sample-app:latest .
docker push registry.local:5000/sample-app:latest

# Verify
curl http://registry.local:5000/v2/_catalog
# → {"repositories":["sample-app"]}
```

### Alternative: Build & push from Mac Host (Docker Desktop)

If you prefer to build and push the image directly from your Mac Host using Docker Desktop, you must configure Docker Desktop to trust the local insecure registry and route traffic correctly:

1. Open **Docker Desktop Settings** (Gear icon).
2. Go to **Docker Engine**.
3. Add `"host.docker.internal:5001"` to the `"insecure-registries"` array in your JSON config.
4. Click **Apply & restart**.
5. Once Docker restarts, build, tag, and push the image:

```bash
docker build -t sample-app:latest .
docker tag sample-app:latest host.docker.internal:5001/sample-app:latest
docker push host.docker.internal:5001/sample-app:latest
```

*(Note: The Kubernetes cluster will correctly pull the image as `registry.local:5000` because the repository matches! You don't need to change image names in your k8s manifests.)*

### 2. Deploy to Kubernetes

Since the cluster setup automatically exports your kubeconfig to the host, you can deploy straight from your Mac:

```bash
kubectl --kubeconfig ~/Installed/k8s/vagrant/config apply -f k8s-deploy.yaml
kubectl --kubeconfig ~/Installed/k8s/vagrant/config get pods -w
```

### 3. Test

The application is exposed via a LoadBalancer. You can grab its external IP and hit it directly from your Mac:

```bash
# Get the EXTERNAL-IP assigned by MetalLB (e.g., 192.168.56.100)
kubectl --kubeconfig ~/Installed/k8s/vagrant/config get svc sample-app

# Test the endpoint
curl http://<EXTERNAL-IP>
```

Expected:
```json
{
  "message": "🚀 Hello from the Local Registry!",
  "hostname": "sample-app-xxxxx",
  "platform": "linux",
  "uptime": "12s",
  "timestamp": "2026-03-18T12:00:00.000Z"
}
```

### 4. Cleanup

```bash
kubectl delete -f /vagrant/../sample-app/k8s-deploy.yaml
```

