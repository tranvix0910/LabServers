#!/bin/bash
set -euo pipefail

echo "============================================="
echo " [K8s Setup] Master node initialization"
echo "============================================="

MASTER_IP="192.168.81.101"
K8S_USER="kubernetes"
K8S_HOME="/home/${K8S_USER}"

# -----------------------------------------------
# 1. Initialize the Kubernetes cluster
# -----------------------------------------------
echo "[1/4] Initializing Kubernetes cluster..."
kubeadm init \
  --apiserver-advertise-address="${MASTER_IP}" \
  --pod-network-cidr=192.168.0.0/16 \
  --node-name=k8s-master

# -----------------------------------------------
# 2. Configure kubectl for kubernetes user
# -----------------------------------------------
echo "[2/4] Configuring kubectl for user '${K8S_USER}'..."
mkdir -p "${K8S_HOME}/.kube"
cp -i /etc/kubernetes/admin.conf "${K8S_HOME}/.kube/config"
chown -R $(id -u ${K8S_USER}):$(id -g ${K8S_USER}) "${K8S_HOME}/.kube"

# Also configure for root (useful for provisioning)
mkdir -p /root/.kube
cp -i /etc/kubernetes/admin.conf /root/.kube/config

# -----------------------------------------------
# 3. Install Calico CNI network plugin
# -----------------------------------------------
echo "[3/4] Installing Calico CNI plugin (v3.30.0)..."
export KUBECONFIG=/etc/kubernetes/admin.conf
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.30.0/manifests/calico.yaml

# -----------------------------------------------
# 4. Generate join command for worker nodes
# -----------------------------------------------
echo "[4/4] Generating join command for workers..."
kubeadm token create --print-join-command > /tmp/join-command.sh
chmod +x /tmp/join-command.sh

echo "============================================="
echo " [K8s Setup] Master node READY!"
echo " Join command saved to: /tmp/join-command.sh"
echo "============================================="

