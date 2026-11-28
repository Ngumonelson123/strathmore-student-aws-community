#!/usr/bin/env bash
# Render the EKS overlay with a specific image (no kustomize binary needed).
#   ./scripts/render-eks.sh <full-image-uri:tag>
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${1:?usage: render-eks.sh <image-uri:tag>}"
kubectl kustomize "$ROOT_DIR/k8s/overlays/eks" | sed -E "s#image: codetocloud-app\$#image: ${IMAGE}#"
