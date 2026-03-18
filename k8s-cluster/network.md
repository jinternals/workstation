# Local Kubernetes Network Architecture

This document explains how traffic flows from your Mac host down to a Kubernetes Pod running inside the Vagrant cluster, specifically highlighting how **MetalLB** bridges the Host-Only network to the internal Calico CNI.

## Architecture Flow

```mermaid
graph TD
    subgraph "Mac Host (Your Computer)"
        Browser["Browser / curl\n(Target: 192.168.56.100)"]
        MacRouting["Mac OS Routing Table\n(Routes 192.168.56.* -> link#18)"]
        HostAdapter["Virtual Interface (vmnet1 / vboxnet0)\nIP: 192.168.56.1"]
    end

    subgraph "Vagrant Private Network (192.168.56.0/24)"
        Worker3["k8s-worker-3\n192.168.56.13\n(MetalLB Speaker Active)"]
        Worker2["k8s-worker-2\n192.168.56.12"]
        Worker1["k8s-worker-1\n192.168.56.11"]
    end

    subgraph "Kubernetes CNI (Calico Route Table)"
        KubeProxy["kube-proxy IP Tables"]
        PodNetwork["Pod CIDR 10.244.x.x"]
    end

    subgraph "Application"
        Pod1["Sample App Pod 1"]
        Pod2["Sample App Pod 2"]
    end

    Browser -- "1. HTTP Request" --> MacRouting
    MacRouting -- "2. Subnet Match" --> HostAdapter
    HostAdapter -- "3. ARP Resolution Broadcast" --> Worker3
    Worker3 -- "4. Traffic Intercepted" --> KubeProxy
    KubeProxy -- "5. IPVS/Iptables Load Balancing" --> PodNetwork
    PodNetwork -. "6. VXLAN / IP-in-IP Encap" .-> Pod1
    PodNetwork -. "6. VXLAN / IP-in-IP Encap" .-> Pod2
```

## Layer-by-Layer Breakdown

### Layer 1: Vagrant's Virtual Private Network
When the cluster is provisioned, Vagrant configures a **Host-Only Network Adapter** on the Mac host. 
The Mac is assigned an IP on this subnet (e.g., `192.168.56.1`), and every Vagrant VM gets its corresponding IP (e.g., `192.168.56.11`). Because the Mac shares this explicit subnet with the VMs, it can communicate natively with any node's IP over Ethernet without any port forwarding whatsoever.

### Layer 2: MetalLB L2 Advertisement (The Bridge)
When MetalLB is assigned the IP range `192.168.56.100 - 200`, it gives those IPs to `LoadBalancer` services. However, those IPs don't technically exist on any physical network interface. 
To fix this, MetalLB elects a single worker node to act as the "Speaker" for each IP. That speaker sends out **ARP Packets** (Address Resolution Protocol) across the entire `192.168.56.x` subnet declaring: _"The MAC address for `192.168.56.100` is actually my own physical network interface MAC address!"_

When the Mac attempts to `curl 192.168.56.100`, its routing table queries the Host-Only Network Adapter for that IP, receives the Speaker node's MAC address back via ARP, and immediately routes the traffic straight to that specific worker VM (e.g., `k8s-worker-3`).

### Layer 3: Kube-Proxy & Calico Network 
Once the HTTP request physically reaches the `k8s-worker-3` Linux network interface, **it never reaches a local process on the node**. 
Instead, `kube-proxy` (which manages IP tables rules alongside Calico) intercepts the packet instantly because it recognizes that `192.168.56.100` belongs to a Kubernetes Service. 

### Layer 4: Pod-to-Pod Routing
`kube-proxy` evaluates its internal routing table and sees that the service maps to the deployed application Pods living on the `10.244.x.x` Calico subnet. It rewrites the destination IP of the packet to target one of the pods randomly. 
If the chosen pod lives on a different node (e.g., `k8s-worker-1`), **Calico** wraps the packet (using an IP-in-IP or VXLAN tunnel) and routes it securely over the internal network to `k8s-worker-1`, where it is unwrapped and delivered to the application pod.
