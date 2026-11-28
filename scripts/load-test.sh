#!/usr/bin/env bash
# Generate CPU load from inside the cluster so the HorizontalPodAutoscaler scales out.
#   ./scripts/load-test.sh start [workers]   |   ./scripts/load-test.sh stop
source "$(dirname "$0")/config.sh"
ACTION="${1:-start}"
WORKERS="${2:-2}"

echo "(kubectl context: $(kubectl config current-context))"
case "$ACTION" in
  start)
    step "Starting $WORKERS load generators against http://$APP_NAME/load"
    for i in $(seq 1 "$WORKERS"); do
      kubectl -n "$NAMESPACE" run "load-$i" --image=busybox:1.36 --restart=Never --labels=role=load \
        -- /bin/sh -c "while true; do wget -q -O /dev/null http://$APP_NAME/load?ms=200; done" >/dev/null
    done
    ok "Load running. Watch it scale:"
    echo "    kubectl -n $NAMESPACE get hpa,pods -w"
    echo "Stop with: ./scripts/load-test.sh stop"
    ;;
  stop)
    kubectl -n "$NAMESPACE" delete pod -l role=load --now >/dev/null 2>&1 || true
    ok "Load stopped. The HPA scales back down after ~30-60s."
    ;;
  *) die "usage: $0 start [workers] | stop" ;;
esac
