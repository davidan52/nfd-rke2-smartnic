#!/usr/bin/env bash
# Deploy NFD via Helm on RKE2
# Usage: ./install.sh [namespace]

set -euo pipefail

NAMESPACE="${1:-node-feature-discovery}"
CHART="oci://registry.k8s.io/nfd/charts/node-feature-discovery"
VERSION="0.18.3"
RELEASE="nfd"

# RKE2 uses a non-standard kubeconfig location
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/rke2/rke2.yaml}"

echo "==> Creating namespace ${NAMESPACE}"
kubectl create namespace "${NAMESPACE}" --dry-run=client -o yaml | kubectl apply -f -

echo "==> Installing NFD ${VERSION} into ${NAMESPACE}"
helm upgrade --install "${RELEASE}" "${CHART}" \
  --version "${VERSION}" \
  --namespace "${NAMESPACE}" \
  --values "$(dirname "$0")/values.yaml" \
  --wait \
  --timeout 5m

echo "==> Applying NodeFeatureRules"
kubectl apply -f "$(dirname "$0")/../nodefeaturerules/" -n "${NAMESPACE}"

echo "==> Done. Node labels will appear within ~60s"
kubectl get nodes --show-labels | tr ',' '\n' | grep "feature.node.kubernetes.io" | sort -u | head -40
