#!/usr/bin/env bash
# Tear down EVERYTHING created for the AWS part, so nothing keeps billing.
source "$(dirname "$0")/config.sh"

step "1/4  Deleting the app first (so Kubernetes removes the Network Load Balancer)"
if aws eks describe-cluster --name "$EKS_CLUSTER" --region "$AWS_REGION" >/dev/null 2>&1; then
  aws eks update-kubeconfig --name "$EKS_CLUSTER" --region "$AWS_REGION" --alias "eks-$EKS_CLUSTER" >/dev/null
  kubectl delete namespace "$NAMESPACE" --ignore-not-found --wait=true --timeout=180s || true
  sleep 20   # give the cloud controller time to delete the NLB
fi

step "2/4  Deleting EKS cluster '$EKS_CLUSTER' (~10 min)"
eksctl delete cluster --name "$EKS_CLUSTER" --region "$AWS_REGION" --wait || warn "cluster not found"

step "3/4  Deleting ECR repository '$ECR_REPO'"
aws ecr delete-repository --repository-name "$ECR_REPO" --region "$AWS_REGION" --force >/dev/null 2>&1 || warn "repo not found"

step "4/4  Deleting GitHub deploy role '$GITHUB_ROLE_NAME'"
aws iam delete-role-policy --role-name "$GITHUB_ROLE_NAME" --policy-name deploy 2>/dev/null || true
aws iam delete-role --role-name "$GITHUB_ROLE_NAME" 2>/dev/null || warn "role not found"

ok "All workshop AWS resources deleted. (The GitHub OIDC provider is free and left in place.)"
