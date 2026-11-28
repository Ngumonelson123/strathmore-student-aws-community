#!/usr/bin/env bash
source "$(dirname "$0")/config.sh"
step "Deleting kind cluster '$KIND_CLUSTER'"
kind delete cluster --name "$KIND_CLUSTER"
ok "Local environment removed"
