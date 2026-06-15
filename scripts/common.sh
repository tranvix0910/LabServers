#!/bin/bash
set -euo pipefail

echo "============================================="
echo " [K8s Setup] Common setup for all nodes"
echo "============================================="

# -----------------------------------------------
# 1. Add host entries for all nodes
# -----------------------------------------------
echo "[1/10] Adding host entries..."
cat >> /etc/hosts <<EOF
192.168.81.101 k8s-master
192.168.81.102 k8s-worker1
192.168.81.103 k8s-worker2
EOF

# -----------------------------------------------
# 2. Create kubernetes user
# -----------------------------------------------
echo "[2/10] Creating kubernetes user..."
if ! id "kubernetes" &>/dev/null; then
  useradd -m -s /bin/bash kubernetes
  echo "kubernetes:kubernetes" | chpasswd
  usermod -aG sudo kubernetes
  echo "kubernetes ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/kubernetes
fi

# -----------------------------------------------
# 3. Turn off swap
# -----------------------------------------------
echo "[3/10] Disabling swap..."
swapoff -a
sed -i '/swap/s/^/#/' /etc/fstab

# -----------------------------------------------
# 4. Load kernel modules
# -----------------------------------------------
echo "[4/10] Configuring kernel modules..."
cat > /etc/modules-load.d/containerd.conf <<EOF
overlay
br_netfilter
EOF

modprobe overlay
modprobe br_netfilter

# -----------------------------------------------
# 5. Configure sysctl for Kubernetes networking
# -----------------------------------------------
echo "[5/10] Configuring sysctl network parameters..."
cat > /etc/sysctl.d/kubernetes.conf <<EOF
net.bridge.bridge-nf-call-ip6tables = 1
net.bridge.bridge-nf-call-iptables = 1
net.ipv4.ip_forward = 1
EOF

sysctl --system

# -----------------------------------------------
# 6. Install prerequisite packages
# -----------------------------------------------
echo "[6/10] Installing prerequisite packages..."
apt-get update -y
apt-get install -y \
  curl \
  gnupg2 \
  software-properties-common \
  apt-transport-https \
  ca-certificates \
  sshpass

# -----------------------------------------------
# 7. Add Docker repository & install containerd
# -----------------------------------------------
echo "[7/10] Adding Docker repository..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/trusted.gpg.d/docker.gpg
add-apt-repository -y "deb [arch=amd64] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable"

echo "[8/10] Installing containerd..."
apt-get update -y
apt-get install -y containerd.io

# -----------------------------------------------
# 8. Configure containerd with SystemdCgroup
# -----------------------------------------------
echo "[9/10] Configuring containerd..."
containerd config default | tee /etc/containerd/config.toml >/dev/null 2>&1
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml

systemctl restart containerd
systemctl enable containerd

# -----------------------------------------------
# 9. Add Kubernetes repository & install components
# -----------------------------------------------
echo "[10/10] Installing Kubernetes components (v1.30)..."
mkdir -p /etc/apt/keyrings
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.30/deb/Release.key | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.30/deb/ /" | tee /etc/apt/sources.list.d/kubernetes.list

apt-get update -y
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl

echo "============================================="
echo " [K8s Setup] Common setup COMPLETE!"
echo "============================================="
