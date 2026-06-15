#!/bin/bash
set -euo pipefail

echo "============================================="
echo " [K8s Setup] Worker node joining cluster"
echo "============================================="

MASTER_IP="192.168.81.101"

# -----------------------------------------------
# 1. Wait for master API server to be ready
# -----------------------------------------------
echo "[1/2] Waiting for master API server at ${MASTER_IP}:6443..."
MAX_RETRIES=60
RETRY_INTERVAL=10
RETRY_COUNT=0

while ! curl -sk --connect-timeout 5 "https://${MASTER_IP}:6443/healthz" >/dev/null 2>&1; do
  RETRY_COUNT=$((RETRY_COUNT + 1))
  if [ ${RETRY_COUNT} -ge ${MAX_RETRIES} ]; then
    echo "ERROR: Master API server not reachable after ${MAX_RETRIES} retries. Exiting."
    exit 1
  fi
  echo "  Waiting for master... (${RETRY_COUNT}/${MAX_RETRIES})"
  sleep ${RETRY_INTERVAL}
done

echo "  Master API server is reachable!"

# -----------------------------------------------
# 2. Get token and join via SSH to master
# -----------------------------------------------
echo "[2/2] Getting join command from master and joining cluster..."

JOIN_CMD=$(sshpass -p "vagrant" ssh -o StrictHostKeyChecking=no vagrant@${MASTER_IP} \
  "sudo kubeadm token create --print-join-command" 2>/dev/null)

if [ -z "${JOIN_CMD}" ]; then
  echo "ERROR: Failed to get join command from master."
  echo "  Please SSH into master and run: sudo kubeadm token create --print-join-command"
  exit 1
fi

echo "  Join command: ${JOIN_CMD}"
eval "sudo ${JOIN_CMD}"

echo "============================================="
echo " [K8s Setup] Worker node joined successfully!"
echo "============================================="
