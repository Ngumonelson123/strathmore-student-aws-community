#!/usr/bin/env bash
# Create a local Kubernetes cluster (kind), build the app image and deploy it.
source "$(dirname "$0")/config.sh"
cd "$ROOT_DIR"

step "1/5  Creating kind cluster '$KIND_CLUSTER' (skipped if it exists)"
if kind get clusters 2>/dev/null | grep -qx "$KIND_CLUSTER"; then
  ok "cluster already exists"
else
  kind create cluster --config k8s/kind/cluster.yaml --wait 120s
fi
kubectl config use-context "kind-$KIND_CLUSTER" >/dev/null

step "2/5  Building image $IMAGE_NAME:v1"
docker build -t "$IMAGE_NAME:v1" app

step "3/5  Loading image into the cluster nodes (no registry needed locally)"
kind load docker-image "$IMAGE_NAME:v1" --name "$KIND_CLUSTER"

step "4/5  Installing metrics-server (needed for autoscaling)"
if ! kubectl -n kube-system get deploy metrics-server >/dev/null 2>&1; then
  kubectl apply -f "$METRICS_SERVER_URL" >/dev/null
  # kind's kubelets use self-signed certs
  kubectl -n kube-system patch deploy metrics-server --type=json \
    -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]' >/dev/null
fi
ok "metrics-server installed"

step "5/5  Deploying the app"
ensure_namespace
kubectl apply -k k8s/overlays/local
kubectl -n "$NAMESPACE" rollout status deploy/"$APP_NAME" --timeout=120s

echo
kubectl -n "$NAMESPACE" get pods -o wide
echo
ok "App is live at  http://localhost:30080"
