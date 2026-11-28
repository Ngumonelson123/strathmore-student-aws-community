#!/usr/bin/env bash
# Ship a new version locally with a zero-downtime rolling update.
#   ./scripts/local-release.sh v2 "#2ea44f"
source "$(dirname "$0")/config.sh"
cd "$ROOT_DIR"
kubectl config use-context "kind-$KIND_CLUSTER" >/dev/null
VERSION="${1:-v2}"
COLOR="${2:-#2ea44f}"

step "Building $IMAGE_NAME:$VERSION (colour $COLOR)"
docker build --build-arg APP_VERSION="$VERSION" --build-arg APP_COLOR="$COLOR" -t "$IMAGE_NAME:$VERSION" app
kind load docker-image "$IMAGE_NAME:$VERSION" --name "$KIND_CLUSTER"

step "Rolling update -> $VERSION   (watch the browser!)"
kubectl -n "$NAMESPACE" set image deploy/"$APP_NAME" app="$IMAGE_NAME:$VERSION"
kubectl -n "$NAMESPACE" annotate deploy/"$APP_NAME" kubernetes.io/change-cause="release $VERSION" --overwrite >/dev/null
kubectl -n "$NAMESPACE" rollout status deploy/"$APP_NAME" --timeout=120s
kubectl -n "$NAMESPACE" rollout history deploy/"$APP_NAME"
ok "Released $VERSION.  Roll back with:  kubectl -n $NAMESPACE rollout undo deploy/$APP_NAME"
