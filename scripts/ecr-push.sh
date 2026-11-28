#!/usr/bin/env bash
# OPTIONAL student exercise: push your container image to your own Amazon ECR repository.
# Cost: a few cents at most (<500 MB storage). Clean up with:  ./scripts/ecr-push.sh cleanup
source "$(dirname "$0")/config.sh"
cd "$ROOT_DIR"
REPO="${STUDENT_ECR_REPO:-codetocloud-student}"

aws sts get-caller-identity >/dev/null 2>&1 || die "No AWS credentials. Run 'aws configure' (or 'aws sso login') first."
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGISTRY="$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"

if [ "${1:-}" = cleanup ]; then
  aws ecr delete-repository --repository-name "$REPO" --region "$AWS_REGION" --force >/dev/null && ok "Deleted ECR repo $REPO"
  exit 0
fi

step "1/4  Create a private ECR repository '$REPO' in $AWS_REGION"
aws ecr describe-repositories --repository-names "$REPO" --region "$AWS_REGION" >/dev/null 2>&1 \
  || aws ecr create-repository --repository-name "$REPO" --region "$AWS_REGION" \
       --image-scanning-configuration scanOnPush=true >/dev/null
ok "$REGISTRY/$REPO"

step "2/4  Log Docker in to ECR (temporary 12h token)"
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY"

step "3/4  Build & tag the image"
docker build --platform linux/amd64 -t "$REGISTRY/$REPO:v1" app

step "4/4  Push"
docker push "$REGISTRY/$REPO:v1"
ok "Your image is in AWS! See it: https://$AWS_REGION.console.aws.amazon.com/ecr/repositories/private/$ACCOUNT_ID/$REPO"
echo "   Vulnerability scan results appear there in ~1 minute."
echo "   Clean up later with:  ./scripts/ecr-push.sh cleanup"
