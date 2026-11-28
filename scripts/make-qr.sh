#!/usr/bin/env bash
# Write the live EKS URL to docs/eks-url.txt and a QR code to docs/eks-qr.png.
# Re-run whenever the cluster is recreated (the load balancer URL changes).
source "$(dirname "$0")/config.sh"
CTX="eks-$EKS_CLUSTER"
HOST=$(kubectl --context "$CTX" -n "$NAMESPACE" get svc "$APP_NAME" \
         -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)
[ -n "$HOST" ] || die "No load balancer found on $CTX. Is the app deployed? (make eks-deploy or run the pipeline)"
URL="http://$HOST"
echo "$URL" > "$ROOT_DIR/docs/eks-url.txt"

PY="$ROOT_DIR/.venv/bin/python"; [ -x "$PY" ] || PY=python3
if "$PY" -c "import qrcode" 2>/dev/null; then
  "$PY" -c "import qrcode,sys; qrcode.make(sys.argv[1], box_size=14, border=3).save(sys.argv[2])" "$URL" "$ROOT_DIR/docs/eks-qr.png"
elif command -v qrencode >/dev/null; then
  qrencode -s 14 -m 3 -o "$ROOT_DIR/docs/eks-qr.png" "$URL"
else
  die "No QR tool. Install one:  pip install 'qrcode[pil]'   (or: sudo apt install qrencode)"
fi
ok "URL: $URL"
ok "QR:  docs/eks-qr.png  (updated $(date +%H:%M))"
curl -s -m 5 -o /dev/null "$URL/healthz" && ok "URL responds" || warn "URL not answering yet: a new load balancer needs 2-3 min. The QR code is already correct."
