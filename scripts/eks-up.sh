#!/usr/bin/env bash
# Create the EKS cluster + ECR repository. Takes ~15-20 minutes -> run it BEFORE the session.
source "$(dirname "$0")/config.sh"
cd "$ROOT_DIR"

aws sts get-caller-identity >/dev/null || die "AWS credentials not configured"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
warn "This creates billable resources in account $ACCOUNT_ID ($AWS_REGION): ~US\$0.30/hour."
warn "Remember to run ./scripts/eks-down.sh afterwards."

step "1/4  ECR repository '$ECR_REPO'"
aws ecr describe-repositories --repository-names "$ECR_REPO" --region "$AWS_REGION" >/dev/null 2>&1 \
  || aws ecr create-repository --repository-name "$ECR_REPO" --region "$AWS_REGION" \
       --image-scanning-configuration scanOnPush=true --image-tag-mutability MUTABLE >/dev/null
ok "ECR: $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/$ECR_REPO"

step "2/4  EKS cluster '$EKS_CLUSTER' (go grab a coffee ☕)"
if eksctl get cluster --name "$EKS_CLUSTER" --region "$AWS_REGION" >/dev/null 2>&1; then
  ok "cluster already exists"
else
  sed -e "s/__CLUSTER__/$EKS_CLUSTER/" -e "s/__REGION__/$AWS_REGION/" infra/eks/cluster.yaml \
    | eksctl create cluster -f -
fi

step "3/4  kubeconfig"
aws eks update-kubeconfig --name "$EKS_CLUSTER" --region "$AWS_REGION" --alias "eks-$EKS_CLUSTER"

step "4/4  Namespace '$NAMESPACE'"
ensure_namespace
kubectl get nodes -o wide
ok "EKS is ready. Next: ./scripts/eks-deploy.sh  (or push to main and let GitHub Actions deploy)"
