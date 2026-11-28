#!/usr/bin/env bash
# Build -> push to ECR -> deploy to EKS from your laptop.
# This is exactly what the GitHub Actions pipeline does; keep it as the live-demo fallback.
#   ./scripts/eks-deploy.sh [version] [colour]
source "$(dirname "$0")/config.sh"
cd "$ROOT_DIR"

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGISTRY="$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
VERSION="${1:-$(git rev-parse --short HEAD 2>/dev/null || date +%Y%m%d%H%M)}"
COLOR="${2:-#ff9900}"
IMAGE="$REGISTRY/$ECR_REPO:$VERSION"

step "1/4  Logging in to ECR"
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY"

step "2/4  Building $IMAGE (linux/amd64 for the EKS nodes)"
docker build --platform linux/amd64 --build-arg APP_VERSION="$VERSION" --build-arg APP_COLOR="$COLOR" -t "$IMAGE" app

step "3/4  Pushing to ECR"
docker push "$IMAGE"

step "4/4  Deploying to EKS"
aws eks update-kubeconfig --name "$EKS_CLUSTER" --region "$AWS_REGION" --alias "eks-$EKS_CLUSTER" >/dev/null
"$ROOT_DIR/scripts/render-eks.sh" "$IMAGE" | kubectl apply -f -
kubectl -n "$NAMESPACE" rollout status deploy/"$APP_NAME" --timeout=180s

step "Waiting for the Network Load Balancer address"
for _ in $(seq 1 60); do
  HOST=$(kubectl -n "$NAMESPACE" get svc "$APP_NAME" -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)
  [ -n "$HOST" ] && break; sleep 5
done
kubectl -n "$NAMESPACE" get pods -o wide
ok "Deployed $VERSION ->  http://$HOST   (a new NLB needs 2-3 min before DNS resolves)"
"$ROOT_DIR/scripts/make-qr.sh" || true
