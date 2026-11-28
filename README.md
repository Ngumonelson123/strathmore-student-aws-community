# From Code to Cloud 🚀

**Building, Deploying and Scaling Modern Applications** · AWS Student Community Day · Strathmore University
Cloud Infrastructure breakout: DevOps & Kubernetes practical

One small web app that makes Kubernetes *visible*. Every page shows which **pod** and **node** served it, the **version/colour** changes with each release, and a `/load` endpoint triggers **autoscaling**.

```
 ┌──────────────┐  docker build  ┌───────────┐   kubectl apply -k   ┌──────────────────────┐
 │ app/ (Flask) │ ─────────────► │   image   │ ───────────────────► │ kind (your laptop)   │
 └──────────────┘                └───────────┘   k8s/overlays/local │ NodePort :30080      │
        │                                                           └──────────────────────┘
        │ git push                                     same base manifests (k8s/base)
        ▼
 ┌────────────────┐ test → build ┌────────────┐  deploy (OIDC)  ┌───────────────────────────────┐
 │ GitHub Actions │ ───────────► │ Amazon ECR │ ──────────────► │ Amazon EKS                    │
 └────────────────┘              └────────────┘                 │ VPC · private subnets · 2 AZs │
                                                                │ managed nodes · NLB · HPA     │
                                                                └───────────────────────────────┘
```

## 👩‍🎓 Attendees
1. **Before the session:** [docs/PREP-GUIDE.md](docs/PREP-GUIDE.md)
2. **During the session:** [docs/LAB-GUIDE.md](docs/LAB-GUIDE.md)

No install possible? **Code → Codespaces → Create codespace** gets you a ready environment in the browser.

## Quick start (local, free)
```bash
./scripts/check-prereqs.sh
make local-up                 # kind cluster + build + deploy  -> http://localhost:30080
make chaos                    # delete a pod, watch it heal
make load / make unload       # autoscaling 2 -> 5 pods
make release V=v2             # zero-downtime rolling update
make rollback
make local-down
```
Run `make help` for every command.

## AWS (EKS) — billable, ~US$0.30/hour
```bash
make eks-up                                              # ECR + EKS (~20 min)
./scripts/github-oidc-setup.sh <owner>/<repo>            # CI/CD role via OIDC, prints repo variables
make eks-deploy                                          # or: git push to main -> GitHub Actions deploys
make eks-url
make eks-down                                            # delete EVERYTHING when done
```
Settings (region, names) live in [scripts/config.sh](scripts/config.sh). Override any of them with env vars, e.g. `AWS_REGION=eu-west-1 make eks-up`.

## Repository layout
| Path | What |
|---|---|
| `app/` | Flask app, tests, Dockerfile |
| `k8s/base/` | Deployment (probes, limits, rolling update), Service, HPA |
| `k8s/overlays/local` · `k8s/overlays/eks` | NodePort for kind · NLB + zone spreading for EKS |
| `k8s/kind/cluster.yaml` | 3-node local cluster |
| `infra/eks/cluster.yaml` | eksctl: VPC, private managed node group, access entries, metrics-server |
| `.github/workflows/pipeline.yml` | test → build/smoke-test → push to ECR → deploy to EKS |
| `scripts/` | one script per step; all idempotent |
| `docs/` | prep guide, lab guide, facilitator runbook |

## Security notes
- Container runs as non-root, drops all Linux capabilities, has CPU/memory limits.
- GitHub → AWS uses **OIDC** (no stored keys); the role can only push to one ECR repo and edit one Kubernetes namespace, and only from `main`.
- EKS nodes run in private subnets; only the load balancer is public.
