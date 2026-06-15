# Kubernetes On-Premise Lab with Vagrant

Automated provisioning of a **full lab infrastructure** (1 HAProxy + 1 K8s Master + 2 Workers + 2 Utility servers) on local VMware VMs using Vagrant and kubeadm.

> ⚠️ **This repo is Phase 1 — Infrastructure.** Once the cluster is running, proceed to the
> [**Observability**](https://github.com/tranvix0910/Observability) repo to install Prometheus, Grafana, Alertmanager and deploy WineApp.

## Architecture

```
                    ┌─────────────────────────────────────────────────────────┐
       macOS Host   │          Private Network 192.168.81.0/24                │
       /etc/hosts   │                                                         │
          │         │  ┌──────────────┐                                       │
          └────────►│  │   ha-proxy   │  ← Entry point (Port 80/443/8404)     │
                    │  │    .100      │                                       │
                    │  │  1GB / 1CPU  │                                       │
                    │  └──────┬───────┘                                       │
                    │         │ Round-robin                                   │
                    │         ▼                                               │
                    │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
                    │  │  k8s-master  │  │ k8s-worker1  │  │ k8s-worker2  │  │
                    │  │    .101      │  │    .102      │  │    .103      │  │
                    │  │  4GB / 2CPU  │  │  4GB / 2CPU  │  │  4GB / 2CPU  │  │
                    │  │  control-    │  │    worker    │  │    worker    │  │
                    │  │  plane       │  │              │  │              │  │
                    │  └──────────────┘  └──────────────┘  └──────────────┘  │
                    │                                                         │
                    │  ┌──────────────┐  ┌──────────────┐                    │
                    │  │  dev-server  │  │deploy-server │                    │
                    │  │    .104      │  │    .105      │                    │
                    │  │  2GB / 1CPU  │  │  2GB / 1CPU  │                    │
                    │  └──────────────┘  └──────────────┘                    │
                    └─────────────────────────────────────────────────────────┘
```

## Prerequisites

- [Vagrant](https://www.vagrantup.com/downloads) >= 2.3
- [VirtualBox](https://www.virtualbox.org/wiki/Downloads) >= 7.0
- At least **16 GB** of free RAM (12 GB for K8s nodes + headroom)
- At least **60 GB** of free disk space

## Quick Start

```bash
# Clone or navigate to this directory
cd LabServers

# Bring up the entire K8s cluster
vagrant up k8s-master k8s-worker1 k8s-worker2

# Verify the cluster
vagrant ssh k8s-master -c "sudo -u kubernetes kubectl get nodes"
```

## Project Structure

```
LabServers/
├── Vagrantfile              # VM definitions and provisioning config
├── README.md                # This file
└── scripts/
    ├── common.sh            # Shared setup for all K8s nodes
    ├── master.sh            # Master-specific initialization
    ├── worker.sh            # Worker join logic
    └── join-command.sh      # Auto-generated join token (created at runtime)
```

## VM Inventory

| Name           | IP Address      | RAM   | CPUs | Role                          |
|----------------|-----------------|-------|------|-------------------------------|
| ha-proxy       | 192.168.81.100  | 1 GB  | 1    | Load Balancer (HAProxy)       |
| k8s-master     | 192.168.81.101  | 4 GB  | 2    | Control Plane                 |
| k8s-worker1    | 192.168.81.102  | 4 GB  | 2    | Worker                        |
| k8s-worker2    | 192.168.81.103  | 4 GB  | 2    | Worker                        |
| dev-server     | 192.168.81.104  | 2 GB  | 1    | Development                   |
| deploy-server  | 192.168.81.105  | 2 GB  | 1    | CI/CD Deployment              |

## Provisioning Details

### Phase 1 — Common Setup (`scripts/common.sh`)

Runs on **all 3 K8s nodes**:

1. **Host entries** — Adds all node IPs to `/etc/hosts`
2. **User creation** — Creates `kubernetes` user with passwordless sudo
3. **Swap disabled** — Turns off swap (required by kubelet)
4. **Kernel modules** — Loads `overlay` and `br_netfilter`
5. **Sysctl config** — Enables bridge netfilter and IP forwarding
6. **Containerd** — Installs from Docker repo, enables `SystemdCgroup`
7. **Kubernetes tools** — Installs `kubelet`, `kubeadm`, `kubectl` v1.30 (held from auto-update)

### Phase 2 — Master Init (`scripts/master.sh`)

Runs on **k8s-master** only:

1. `kubeadm init` with API server advertised on `192.168.81.101`
2. Configures `kubectl` for the `kubernetes` user
3. Deploys [Calico](https://www.tigera.io/project-calico/) v3.30.0 as the CNI plugin
4. Generates a join command and saves it to the shared folder

### Phase 3 — Worker Join (`scripts/worker.sh`)

Runs on **each worker** node:

1. Waits for the join command file (up to 5 minutes)
2. Executes `kubeadm join` automatically

## Usage

### Start the K8s cluster

```bash
# All 3 nodes (recommended — sequential, master first)
vagrant up k8s-master k8s-worker1 k8s-worker2
```

### Start non-K8s VMs

```bash
vagrant up dev-server deploy-server
```

### SSH into a node

```bash
vagrant ssh k8s-master
vagrant ssh k8s-worker1
vagrant ssh k8s-worker2
```

### Check cluster status

```bash
vagrant ssh k8s-master -c "sudo -u kubernetes kubectl get nodes"
```

Expected output:

```
NAME           STATUS   ROLES           AGE     VERSION
k8s-master     Ready    control-plane   6m47s   v1.30.x
k8s-worker1    Ready    <none>          4m6s    v1.30.x
k8s-worker2    Ready    <none>          3m59s   v1.30.x
```

### Destroy and recreate

```bash
# Destroy K8s cluster only
vagrant destroy k8s-master k8s-worker1 k8s-worker2 -f

# Remove the auto-generated join command
rm -f scripts/join-command.sh

# Recreate
vagrant up k8s-master k8s-worker1 k8s-worker2
```

## Software Versions

| Component   | Version |
|-------------|---------|
| Ubuntu      | 24.04   |
| Kubernetes  | 1.30.x  |
| Containerd  | Latest  |
| Calico CNI  | 3.30.0  |

## Troubleshooting

### Worker fails to join

If a worker times out waiting for the join command:

```bash
# Manually generate a new join token on the master
vagrant ssh k8s-master -c "sudo kubeadm token create --print-join-command"

# SSH into the worker and run the join command manually
vagrant ssh k8s-worker1
sudo kubeadm join 192.168.81.101:6443 --token <token> --discovery-token-ca-cert-hash <hash>
```

### Nodes stuck in NotReady

This usually means the Calico CNI is still initializing. Wait a few minutes and check again:

```bash
vagrant ssh k8s-master -c "sudo -u kubernetes kubectl get pods -n kube-system"
```

### Reset a node

```bash
vagrant ssh k8s-worker1
sudo kubeadm reset -f
sudo rm -rf /etc/cni/net.d /var/lib/kubelet /etc/kubernetes
```

### Network conflicts

The pod network CIDR (`192.168.0.0/16`) is Calico's default. If it conflicts with your host network, modify the `--pod-network-cidr` flag in `scripts/master.sh` and update the Calico manifest accordingly.

## Basic Vagrant Commands

Here are some essential Vagrant commands to manage your virtual machines. Run these commands from the directory containing the `Vagrantfile`:

*   **Start VMs**: `vagrant up --provider=vmware_desktop`
*   **Shut down all VMs**: `vagrant halt`
*   **Shut down a specific VM**: `vagrant halt <vm_name>` (e.g., `vagrant halt dev-server`)
*   **Suspend VMs (Save state)**: `vagrant suspend`
*   **Restart VMs**: `vagrant reload`
*   **Delete all VMs**: `vagrant destroy -f`
*   **Check status**: `vagrant status`
*   **SSH into a VM**: `vagrant ssh <vm_name>` (e.g., `vagrant ssh k8s-master`)

## Next Steps — Observability Layer

Sau khi cluster đã hoạt động (`kubectl get nodes` hiện `Ready`), chuyển sang repo **Observability** để:

| Bước | Nội dung | IP liên quan |
|------|----------|--------------|
| 1 | Cài HAProxy trên VM `ha-proxy` | `192.168.81.100` |
| 2 | Cấu hình `/etc/hosts` trên macOS | trỏ về `.100` |
| 3 | Cài Ingress Nginx + Cert-Manager + Rancher | `.101/.102/.103` |
| 4 | Cài kube-prometheus-stack | namespace `monitoring` |
| 5 | Deploy WineApp + ServiceMonitor | namespace `wineapp` |
| 6 | Cấu hình Alertmanager → Telegram | - |

👉 **[Observability Repository](https://github.com/tranvix0910/Observability)** — Prometheus · Grafana · Alertmanager · WineApp (Google SRE)

---

## License

This project is for personal lab and learning purposes.
