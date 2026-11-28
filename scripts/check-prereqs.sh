#!/usr/bin/env bash
# Run this BEFORE the workshop: ./scripts/check-prereqs.sh
source "$(dirname "$0")/config.sh"
set +e
fail=0

check() { # name, command, required(yes/no)
  local name=$1 cmd=$2 required=$3
  if out=$(eval "$cmd" 2>/dev/null | head -1) && [ -n "$out" ]; then
    ok "$name: $out"
  elif [ "$required" = yes ]; then
    echo "${c_red}✘ $name not found (required)${c_off}"; fail=1
  else
    warn "$name not found (only needed for the optional AWS part)"
  fi
}

step "Required for the hands-on lab"
check "git"     "git --version" yes
check "docker"  "docker --version" yes
check "kubectl" "kubectl version --client 2>/dev/null | head -1" yes
check "kind"    "kind version" yes

step "Docker engine"
if docker info >/dev/null 2>&1; then ok "Docker is running"; else echo "${c_red}✘ Docker is installed but not running - start Docker Desktop / the docker service${c_off}"; fail=1; fi

step "Optional: AWS part"
check "aws cli" "aws --version" no
check "eksctl"  "eksctl version" no
if aws sts get-caller-identity >/dev/null 2>&1; then
  ok "AWS credentials work (account $(aws sts get-caller-identity --query Account --output text))"
else
  warn "AWS credentials not configured (run 'aws configure' or 'aws sso login') - optional"
fi

step "Ports"
if (command -v ss >/dev/null && ss -ltn 2>/dev/null | grep -q ':30080 ') || (command -v lsof >/dev/null && lsof -iTCP:30080 -sTCP:LISTEN >/dev/null 2>&1); then
  if kind get clusters 2>/dev/null | grep -qx "$KIND_CLUSTER"; then ok "port 30080 used by the workshop cluster"; else echo "${c_red}✘ port 30080 is in use - stop whatever is using it${c_off}"; fail=1; fi
else
  ok "port 30080 is free"
fi

step "Resources"
if command -v free >/dev/null; then
  mem=$(free -g | awk '/Mem:/ {print $2}'); [ "${mem:-0}" -ge 7 ] && ok "RAM: ${mem}G" || warn "RAM: ${mem}G - use a single worker in k8s/kind/cluster.yaml"
fi

echo
if [ $fail -eq 0 ]; then ok "You're ready for the workshop! 🎉"; else die "Fix the items marked ✘ above (see docs/PREP-GUIDE.md)"; fi
