# From Code to Cloud - one-word commands for the live demo.  `make help`
.DEFAULT_GOAL := help
NS := codetocloud
V ?= v2
C ?= \#2ea44f

help: ## Show all commands
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

check: ## Verify laptop prerequisites
	@./scripts/check-prereqs.sh

test: ## Run unit tests
	cd app && python3 -m pytest -q

run: ## Run the app in Docker only (no Kubernetes) on localhost:8000
	docker build -t codetocloud-app:v1 app && docker run --rm -p 8000:8081 codetocloud-app:v1

local-up: ## Create kind cluster, build & deploy v1
	@./scripts/local-up.sh

release: ## Rolling update locally:  make release V=v3 C=#8250df
	@./scripts/local-release.sh $(V) "$(C)"

rollback: ## Undo the last rollout
	kubectl -n $(NS) rollout undo deploy/codetocloud && kubectl -n $(NS) rollout status deploy/codetocloud

load: ## Start load to trigger autoscaling
	@./scripts/load-test.sh start 2

unload: ## Stop the load
	@./scripts/load-test.sh stop

watch: ## Watch HPA + pods
	kubectl -n $(NS) get hpa,pods -o wide -w

chaos: ## Delete a random pod and watch Kubernetes heal it
	kubectl -n $(NS) delete $$(kubectl -n $(NS) get pod -l app=codetocloud -o name | shuf -n1) --wait=false
	kubectl -n $(NS) get pods -l app=codetocloud -w

use-local: ## Point kubectl at the local kind cluster
	kubectl config use-context kind-codetocloud

use-eks: ## Point kubectl at the EKS cluster
	kubectl config use-context eks-codetocloud

local-down: ## Delete the local cluster
	@./scripts/local-down.sh

eks-up: ## Create EKS + ECR (~20 min, billable)
	@./scripts/eks-up.sh

eks-deploy: ## Build, push to ECR and deploy to EKS from this laptop
	@./scripts/eks-deploy.sh

eks-url: ## Print the public EKS URL
	@echo "http://$$(kubectl -n $(NS) get svc codetocloud -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"

ecr-push: ## (Students, optional) push your image to YOUR own ECR
	@./scripts/ecr-push.sh

qr: ## Refresh docs/eks-url.txt + docs/eks-qr.png from the live EKS load balancer
	@./scripts/make-qr.sh

eks-check: ## List workshop AWS resources still running (deletes nothing)
	@./scripts/eks-down.sh --dry-run

eks-down: ## Destroy ALL workshop AWS resources (asks to confirm), then verify
	@./scripts/eks-down.sh
