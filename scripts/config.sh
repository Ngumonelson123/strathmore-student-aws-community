#!/usr/bin/env bash
# Shared settings. Override any of these by exporting them before running a script,
# e.g.  AWS_REGION=eu-west-1 ./scripts/eks-up.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ROOT_DIR
export APP_NAME="${APP_NAME:-codetocloud}"
export NAMESPACE="${NAMESPACE:-codetocloud}"
export IMAGE_NAME="${IMAGE_NAME:-codetocloud-app}"
export KIND_CLUSTER="${KIND_CLUSTER:-codetocloud}"

export AWS_REGION="${AWS_REGION:-us-east-1}"
export EKS_CLUSTER="${EKS_CLUSTER:-codetocloud}"
export ECR_REPO="${ECR_REPO:-codetocloud-app}"
export GITHUB_ROLE_NAME="${GITHUB_ROLE_NAME:-codetocloud-github-deployer}"

METRICS_SERVER_URL="https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml"
export METRICS_SERVER_URL

c_blue=$'\033[1;34m'; c_green=$'\033[1;32m'; c_yellow=$'\033[1;33m'; c_red=$'\033[1;31m'; c_off=$'\033[0m'
step() { echo; echo "${c_blue}==> $*${c_off}"; }
ok()   { echo "${c_green}✔ $*${c_off}"; }
warn() { echo "${c_yellow}! $*${c_off}"; }
die()  { echo "${c_red}✘ $*${c_off}" >&2; exit 1; }

ensure_namespace() {
  kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
}
