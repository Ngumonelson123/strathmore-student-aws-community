#!/usr/bin/env bash
set -euo pipefail
ARCH=$(uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')
# kind
curl -fsSLo /tmp/kind "https://kind.sigs.k8s.io/dl/v0.29.0/kind-linux-${ARCH}"
sudo install -m 0755 /tmp/kind /usr/local/bin/kind
# eksctl (optional AWS part)
curl -fsSL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_${ARCH}.tar.gz" | tar xz -C /tmp
sudo install -m 0755 /tmp/eksctl /usr/local/bin/eksctl
pip install --user -r app/requirements.txt -r app/requirements-dev.txt
echo "✔ Workshop environment ready. Run: ./scripts/check-prereqs.sh"
