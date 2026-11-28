#!/usr/bin/env bash
# Install metrics-server (measures pod CPU/memory; the autoscaler needs it). Safe to re-run.
source "$(dirname "$0")/config.sh"
if kubectl -n kube-system get deploy metrics-server >/dev/null 2>&1; then
  ok "metrics-server already installed"
else
  kubectl apply -f "$METRICS_SERVER_URL" >/dev/null
  # kind's kubelets use self-signed certificates
  kubectl -n kube-system patch deploy metrics-server --type=json \
    -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]' >/dev/null
  ok "metrics-server installed (needs ~30-60 s before CPU numbers appear)"
fi
