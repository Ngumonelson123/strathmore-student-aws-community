#!/usr/bin/env bash
# Let GitHub Actions deploy to AWS with short-lived OIDC credentials (no access keys in GitHub!).
#   ./scripts/github-oidc-setup.sh                 # workshop repo (default)
#   ./scripts/github-oidc-setup.sh <owner>/<repo>  # your fork
# Creates: IAM OIDC provider (once per account), an IAM role that only this repo's main
# branch can assume, ECR push rights, and an EKS access entry limited to one namespace.
source "$(dirname "$0")/config.sh"
# Defaults to the workshop repo; pass another "<owner>/<repo>" to use a fork.
REPO="${1:-Ngumonelson123/strathmore-student-aws-community}"
aws sts get-caller-identity >/dev/null 2>&1 || die "AWS credentials not working - run 'aws configure' first"
aws eks describe-cluster --name "$EKS_CLUSTER" --region "$AWS_REGION" >/dev/null 2>&1 \
  || die "EKS cluster '$EKS_CLUSTER' not found in $AWS_REGION. Run 'make eks-up' first (~20 min), then rerun this script."
echo "  Repo: $REPO   Cluster: $EKS_CLUSTER ($AWS_REGION)"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
PROVIDER_ARN="arn:aws:iam::$ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com"

step "1/4  GitHub OIDC identity provider"
if aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$PROVIDER_ARN" >/dev/null 2>&1; then
  ok "already exists"
else
  aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com \
    --client-id-list sts.amazonaws.com >/dev/null
  ok "created"
fi

# Newer GitHub repos use an "immutable" subject (repo:owner@id/name@id). Ask GitHub which one.
SUB_PREFIX="repo:$REPO"
if command -v gh >/dev/null && P=$(gh api "repos/$REPO/actions/oidc/customization/sub" --jq '.sub_claim_prefix // empty' 2>/dev/null) && [ -n "$P" ]; then
  SUB_PREFIX="$P"
fi
echo "  OIDC subject prefix: $SUB_PREFIX"

step "2/4  IAM role '$GITHUB_ROLE_NAME' (trusts only $REPO: main branch + 'eks' environment)"
TRUST=$(cat <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "$PROVIDER_ARN" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": {
        "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
        "token.actions.githubusercontent.com:sub": [
          "repo:$REPO:ref:refs/heads/main",
          "repo:$REPO:environment:eks",
          "$SUB_PREFIX:ref:refs/heads/main",
          "$SUB_PREFIX:environment:eks"
        ]
      }
    }
  }]
}
JSON
)
if aws iam get-role --role-name "$GITHUB_ROLE_NAME" >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name "$GITHUB_ROLE_NAME" --policy-document "$TRUST"
else
  aws iam create-role --role-name "$GITHUB_ROLE_NAME" --assume-role-policy-document "$TRUST" >/dev/null
fi
ROLE_ARN=$(aws iam get-role --role-name "$GITHUB_ROLE_NAME" --query Role.Arn --output text)

step "3/4  Least-privilege permissions: push to one ECR repo + describe one cluster"
POLICY=$(cat <<JSON
{
  "Version": "2012-10-17",
  "Statement": [
    { "Effect": "Allow", "Action": "ecr:GetAuthorizationToken", "Resource": "*" },
    { "Effect": "Allow",
      "Action": ["ecr:BatchCheckLayerAvailability","ecr:BatchGetImage","ecr:CompleteLayerUpload",
                 "ecr:InitiateLayerUpload","ecr:PutImage","ecr:UploadLayerPart","ecr:DescribeImages"],
      "Resource": "arn:aws:ecr:$AWS_REGION:$ACCOUNT_ID:repository/$ECR_REPO" },
    { "Effect": "Allow", "Action": "eks:DescribeCluster",
      "Resource": "arn:aws:eks:$AWS_REGION:$ACCOUNT_ID:cluster/$EKS_CLUSTER" }
  ]
}
JSON
)
aws iam put-role-policy --role-name "$GITHUB_ROLE_NAME" --policy-name deploy --policy-document "$POLICY"
ok "policy attached"

step "4/4  EKS access entry: edit rights in namespace '$NAMESPACE' only"
if aws eks describe-access-entry --cluster-name "$EKS_CLUSTER" --region "$AWS_REGION" --principal-arn "$ROLE_ARN" >/dev/null 2>&1; then
  ok "access entry already exists"
else
  # a brand-new IAM role takes a few seconds to become visible to EKS -> retry
  for i in 1 2 3 4 5 6; do
    aws eks create-access-entry --cluster-name "$EKS_CLUSTER" --region "$AWS_REGION" \
      --principal-arn "$ROLE_ARN" >/dev/null && break
    [ "$i" = 6 ] && die "could not create access entry"; sleep 10
  done
  ok "access entry created"
fi
aws eks associate-access-policy --cluster-name "$EKS_CLUSTER" --region "$AWS_REGION" \
  --principal-arn "$ROLE_ARN" \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy \
  --access-scope "type=namespace,namespaces=$NAMESPACE" >/dev/null

echo
if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
  step "5/5  Setting GitHub repo variables (enables the deploy job)"
  gh variable set AWS_ROLE_ARN --body "$ROLE_ARN" --repo "$REPO" >/dev/null
  gh variable set AWS_REGION   --body "$AWS_REGION" --repo "$REPO" >/dev/null
  gh variable set EKS_CLUSTER  --body "$EKS_CLUSTER" --repo "$REPO" >/dev/null
  gh variable set ECR_REPO     --body "$ECR_REPO" --repo "$REPO" >/dev/null
  ok "GitHub variables set. The next push to main deploys to EKS."
  exit 0
fi
echo
ok "Done. In GitHub: Settings -> Secrets and variables -> Actions -> Variables, add:"
echo "    AWS_ROLE_ARN  = $ROLE_ARN"
echo "    AWS_REGION    = $AWS_REGION"
echo "    EKS_CLUSTER   = $EKS_CLUSTER"
echo "    ECR_REPO      = $ECR_REPO"
echo "  or with the gh CLI:"
echo "    gh variable set AWS_ROLE_ARN --body $ROLE_ARN --repo $REPO"
