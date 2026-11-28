#!/usr/bin/env bash
# =============================================================================
#  Tear down ALL workshop infrastructure on AWS, then prove nothing is left.
#
#    ./scripts/eks-down.sh --dry-run   # only LIST what exists / would be deleted
#    ./scripts/eks-down.sh             # delete (asks you to type the cluster name)
#    ./scripts/eks-down.sh --yes       # delete without the prompt
#
#  Deletes, in a safe order:
#    1. the app namespace           -> Kubernetes removes the public Network Load Balancer
#    2. any orphaned load balancers  (tagged for this cluster)
#    3. the EKS cluster via eksctl   -> node group, EC2 instances, NAT gateway, Elastic IP,
#                                       VPC, subnets, IAM roles, access entries
#    4. the ECR repository + all images
#    5. the GitHub Actions deploy role (IAM)
#    6. the GitHub repo variable AWS_ROLE_ARN (so later pushes just skip the deploy)
#    7. the local kubeconfig entry
#  Then re-checks every billable resource type and prints a final report.
#
#  Left in place on purpose: the account-wide GitHub OIDC identity provider (free,
#  it existed before the workshop and other projects may use it).
# =============================================================================
source "$(dirname "$0")/config.sh"
set +e   # keep going if one step fails; the final report tells the truth

MODE=delete
case "${1:-}" in
  --dry-run|-n) MODE=dry ;;
  --yes|-y)     MODE=yes ;;
  "")           ;;
  *) die "usage: $0 [--dry-run | --yes]" ;;
esac

GITHUB_REPO="${GITHUB_REPO:-Ngumonelson123/strathmore-student-aws-community}"
AWS="aws --region $AWS_REGION"
aws sts get-caller-identity >/dev/null 2>&1 || die "AWS credentials not working - run 'aws configure' / 'aws sso login'"

# ---------------------------------------------------------------- inventory ---
LEFT=0
found() { echo "  ${c_yellow}● $*${c_off}"; LEFT=$((LEFT+1)); }
clear_() { echo "  ${c_green}✔ $*${c_off}"; }

cluster_lbs() {   # ARNs of ELBv2 load balancers tagged as belonging to this cluster
  local arns; arns=$($AWS elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerArn' --output text 2>/dev/null)
  for a in $arns; do
    $AWS elbv2 describe-tags --resource-arns "$a" \
      --query "TagDescriptions[0].Tags[?Key=='kubernetes.io/cluster/$EKS_CLUSTER'] | length(@)" --output text 2>/dev/null \
      | grep -q '^1' && echo "$a"
  done
}

inventory() {
  LEFT=0
  if $AWS eks describe-cluster --name "$EKS_CLUSTER" >/dev/null 2>&1; then
    found "EKS cluster '$EKS_CLUSTER'  (~US\$0.10/h control plane)"
    local ng; ng=$($AWS eks list-nodegroups --cluster-name "$EKS_CLUSTER" --query 'nodegroups' --output text 2>/dev/null)
    [ -n "$ng" ] && found "  node group(s): $ng"
  else clear_ "no EKS cluster '$EKS_CLUSTER'"; fi

  local ec2; ec2=$($AWS ec2 describe-instances \
      --filters "Name=tag:eks:cluster-name,Values=$EKS_CLUSTER" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
      --query 'Reservations[].Instances[].[InstanceId,InstanceType]' --output text 2>/dev/null)
  [ -n "$ec2" ] && found "EC2 worker instances: $(echo $ec2)" || clear_ "no EC2 worker instances"

  local lbs; lbs=$(cluster_lbs)
  [ -n "$lbs" ] && found "load balancer(s): $(for a in $lbs; do echo -n "${a##*:loadbalancer/} "; done)" || clear_ "no cluster load balancers"

  local nat; nat=$($AWS ec2 describe-nat-gateways \
      --filter "Name=tag:alpha.eksctl.io/cluster-name,Values=$EKS_CLUSTER" "Name=state,Values=pending,available,deleting" \
      --query 'NatGateways[].NatGatewayId' --output text 2>/dev/null)
  [ -n "$nat" ] && found "NAT gateway(s): $nat  (~US\$0.045/h each)" || clear_ "no NAT gateways"

  local eip; eip=$($AWS ec2 describe-addresses \
      --filters "Name=tag:alpha.eksctl.io/cluster-name,Values=$EKS_CLUSTER" --query 'Addresses[].PublicIp' --output text 2>/dev/null)
  [ -n "$eip" ] && found "Elastic IP(s): $eip" || clear_ "no Elastic IPs"

  local vol; vol=$($AWS ec2 describe-volumes \
      --filters "Name=tag-key,Values=kubernetes.io/cluster/$EKS_CLUSTER" --query 'Volumes[].VolumeId' --output text 2>/dev/null)
  [ -n "$vol" ] && found "EBS volume(s): $vol" || clear_ "no leftover EBS volumes"

  local stacks; stacks=$($AWS cloudformation list-stacks \
      --query "StackSummaries[?starts_with(StackName,'eksctl-$EKS_CLUSTER-') && StackStatus!='DELETE_COMPLETE'].[StackName,StackStatus]" \
      --output text 2>/dev/null)
  [ -n "$stacks" ] && found "CloudFormation stacks:"$'\n'"$(echo "$stacks" | sed 's/^/        /')" || clear_ "no eksctl CloudFormation stacks"

  local lg; lg=$($AWS logs describe-log-groups --log-group-name-prefix "/aws/eks/$EKS_CLUSTER/" \
      --query 'logGroups[].logGroupName' --output text 2>/dev/null)
  [ -n "$lg" ] && found "CloudWatch log group(s): $lg" || clear_ "no EKS log groups"

  if $AWS ecr describe-repositories --repository-names "$ECR_REPO" >/dev/null 2>&1; then
    local n; n=$($AWS ecr list-images --repository-name "$ECR_REPO" --query 'length(imageIds)' --output text 2>/dev/null)
    found "ECR repository '$ECR_REPO' ($n images)"
  else clear_ "no ECR repository '$ECR_REPO'"; fi

  if aws iam get-role --role-name "$GITHUB_ROLE_NAME" >/dev/null 2>&1; then
    found "IAM role '$GITHUB_ROLE_NAME' (GitHub deployer, free but should not linger)"
  else clear_ "no IAM role '$GITHUB_ROLE_NAME'"; fi
}

step "Workshop resources in account $(aws sts get-caller-identity --query Account --output text), region $AWS_REGION"
inventory

if [ "$MODE" = dry ]; then
  echo; [ $LEFT -eq 0 ] && ok "Nothing to delete." || warn "$LEFT item(s) above would be deleted. Run without --dry-run to delete."
  exit 0
fi

if [ $LEFT -eq 0 ]; then ok "Nothing to delete. Already clean."; exit 0; fi

if [ "$MODE" != yes ]; then
  echo; echo "${c_red}This PERMANENTLY deletes everything marked ● above.${c_off}"
  read -r -p "Type the cluster name ($EKS_CLUSTER) to confirm: " answer
  [ "$answer" = "$EKS_CLUSTER" ] || die "Confirmation did not match. Nothing was deleted."
fi
START=$SECONDS

# ------------------------------------------------------------------ delete ---
step "1/7  Deleting the app namespace (Kubernetes removes the load balancer)"
if $AWS eks describe-cluster --name "$EKS_CLUSTER" >/dev/null 2>&1; then
  $AWS eks update-kubeconfig --name "$EKS_CLUSTER" --alias "eks-$EKS_CLUSTER" >/dev/null 2>&1
  kubectl --context "eks-$EKS_CLUSTER" -n "$NAMESPACE" delete pod -l role=load --now >/dev/null 2>&1
  kubectl --context "eks-$EKS_CLUSTER" delete namespace "$NAMESPACE" --ignore-not-found --wait=true --timeout=180s \
    && ok "namespace deleted" || warn "namespace delete timed out (continuing)"
  for _ in $(seq 1 18); do [ -z "$(cluster_lbs)" ] && break; sleep 10; done
fi

step "2/7  Removing any orphaned load balancers"
lbs=$(cluster_lbs)
if [ -n "$lbs" ]; then
  for a in $lbs; do $AWS elbv2 delete-load-balancer --load-balancer-arn "$a" && ok "deleted ${a##*:loadbalancer/}"; done
  sleep 30   # let the ENIs detach so the VPC can be deleted
else ok "none"; fi

step "3/7  Deleting EKS cluster '$EKS_CLUSTER' + VPC + NAT gateway (~10-15 min)"
if $AWS eks describe-cluster --name "$EKS_CLUSTER" >/dev/null 2>&1 \
   || [ -n "$($AWS cloudformation list-stacks --query "StackSummaries[?starts_with(StackName,'eksctl-$EKS_CLUSTER-') && StackStatus!='DELETE_COMPLETE'].StackName" --output text)" ]; then
  eksctl delete cluster --name "$EKS_CLUSTER" --region "$AWS_REGION" --wait --disable-nodegroup-eviction \
    && ok "cluster deleted" || warn "eksctl reported a problem (see the final report)"
else ok "already gone"; fi

step "4/7  Deleting ECR repository '$ECR_REPO' and its images"
$AWS ecr delete-repository --repository-name "$ECR_REPO" --force >/dev/null 2>&1 && ok "deleted" || ok "already gone"

step "5/7  Deleting IAM role '$GITHUB_ROLE_NAME'"
if aws iam get-role --role-name "$GITHUB_ROLE_NAME" >/dev/null 2>&1; then
  for p in $(aws iam list-role-policies --role-name "$GITHUB_ROLE_NAME" --query 'PolicyNames' --output text); do
    aws iam delete-role-policy --role-name "$GITHUB_ROLE_NAME" --policy-name "$p"; done
  for p in $(aws iam list-attached-role-policies --role-name "$GITHUB_ROLE_NAME" --query 'AttachedPolicies[].PolicyArn' --output text); do
    aws iam detach-role-policy --role-name "$GITHUB_ROLE_NAME" --policy-arn "$p"; done
  aws iam delete-role --role-name "$GITHUB_ROLE_NAME" && ok "deleted"
else ok "already gone"; fi

step "6/7  Disabling the deploy job in GitHub (removing repo variable AWS_ROLE_ARN)"
if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
  gh variable delete AWS_ROLE_ARN --repo "$GITHUB_REPO" >/dev/null 2>&1 && ok "removed; pushes now run test + build only" || ok "already removed"
else warn "gh CLI not logged in: delete AWS_ROLE_ARN in GitHub -> Settings -> Variables yourself"; fi

step "7/7  Cleaning local kubeconfig"
kubectl config delete-context "eks-$EKS_CLUSTER" >/dev/null 2>&1
kubectl config get-contexts -o name 2>/dev/null | grep -qx "kind-$KIND_CLUSTER" && kubectl config use-context "kind-$KIND_CLUSTER" >/dev/null 2>&1
ok "removed context eks-$EKS_CLUSTER"

# ------------------------------------------------------------------ verify ---
step "Final check: is anything still there?"
inventory
echo
MIN=$(( (SECONDS-START)/60 ))
if [ $LEFT -eq 0 ]; then
  ok "ALL CLEAN in ${MIN} min. Nothing from the workshop is billing in $AWS_REGION. 🎉"
  echo "   Optional: confirm in the console under Billing -> Bills tomorrow (charges show with a delay)."
else
  echo "${c_red}✘ $LEFT item(s) still exist.${c_off}"
  echo "   • 'DELETE_IN_PROGRESS' / NAT 'deleting' just needs time: rerun  ./scripts/eks-down.sh --dry-run  in 5 min."
  echo "   • A stack in 'DELETE_FAILED' (usually the VPC, blocked by a leftover ENI/load balancer):"
  echo "     run  ./scripts/eks-down.sh  again, or delete the stack in the CloudFormation console."
  exit 1
fi
