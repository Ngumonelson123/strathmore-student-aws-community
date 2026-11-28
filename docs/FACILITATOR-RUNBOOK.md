# Facilitator Runbook — Nelson (DevOps & Kubernetes + AWS practical)


> **On stage, follow [STAGE-SCRIPT.md](STAGE-SCRIPT.md)**: line-by-line say / type / expect / if-stuck. This runbook is the prep checklist and overview.
Session: **2:00 – 3:20 PM** · "From Code to Cloud: Building, Deploying and Scaling Modern Applications"
Suggested split: **Kadima 2:00–2:25** (AWS infra & architecture) → **Nelson 2:25–3:10** → **joint Q&A 3:10–3:20**

---

## Morning checklist (do before leaving home)

| When | Task | Command |
|---|---|---|
| ≥ 90 min before | EKS + ECR up (takes ~20 min) | `make eks-up` |
| after EKS | GitHub OIDC role + repo variables | `./scripts/github-oidc-setup.sh Ngumonelson123/strathmore-student-aws-community` |
| after OIDC | Trigger first pipeline run, confirm green + URL works | push a commit / *Run workflow* |
| | Get public URL, make a **QR code** for the slide | `make use-eks && make eks-url` |
| | Local cluster warm, v1 deployed | `make use-local && make local-up` |
| | Pre-build v2 so the release is instant | `docker build --build-arg APP_VERSION=v2 --build-arg APP_COLOR=#2ea44f -t codetocloud-app:v2 app` |
| last thing | Reset local demo: fresh pods (one per node) + clean rollout history | `make use-local && kubectl -n codetocloud delete deploy codetocloud && ./scripts/local-up.sh` |
| | Open & `clear` your stage terminals now (don't open new ones on stage) | |
| before 1st deploy | (Optional) official Strathmore logo from the organisers → `app/static/logo.svg` or `.png`, commit | see `app/static/README.md` |
| | Close Slack, notifications, big apps (RAM!) | |
| | Terminal font large, light theme, two tabs: `local` + `eks` | |
| | Phone hotspot ready as a Wi-Fi backup | |

**Screen layout during the demo:** left = browser (app page), right = terminal. Second terminal tab running `make watch`.

---

## Minute-by-minute (45 min)

### 2:25 · Bridge from Kadima (3 min)
> "Kadima showed you *where* apps live on AWS: VPCs, subnets, compute, load balancers. I'll show you *how* code gets there and stays healthy: containers, Kubernetes, and a pipeline that deploys on every push."

Show the diagram from the LAB-GUIDE. Put the repo URL / QR on screen. Students run **Lab 0**.

### 2:28 · Containers (6 min) — Lab 1
- Walk the `Dockerfile` top to bottom: base image, layer caching (requirements first), non-root user, build args.
- `make run`, open localhost:8000.
- **Key line:** "The image is the unit of delivery. The same artifact runs on my laptop, in CI and on EKS."

### 2:34 · Kubernetes on the laptop (10 min) — Labs 2–4
- `make local-up` (already warm, so it re-applies quickly). Students run `./scripts/local-up.sh`.
- Browser: point at the bars, *"two pods, two nodes, the Service spreads requests."*
- Open `k8s/base/deployment.yaml`: **desired state**, replicas, readiness vs liveness, requests/limits.
- **Self-healing:** `make chaos`, then the page stays up and a new pod appears.
- `kubectl scale ... --replicas=4`, new names in the browser.

### 2:44 · Autoscaling + zero-downtime release (8 min) — Labs 5–6
- Tab 2: `make watch`. Tab 1: `make load`. ~60 s later replicas go 2 → 5. Explain HPA = metrics-server + target 50% of *request*.
- `make unload`.
- `make release V=v2` (orange → green, pod by pod). Explain `maxSurge 1 / maxUnavailable 0`.
- `make rollback`, then back to orange. *"Bad deploy? One command."*

### 2:52 · To the cloud — live on EKS (13 min) — Lab 7
1. **Show the AWS console** (EKS → cluster → Compute: 2 nodes in 2 AZs; ECR repo with images; EC2 → Load Balancers: the NLB). Tie back to Kadima's VPC/subnets talk.
2. **QR code on screen.** Everyone opens the EKS URL on their phone. Point out EKS node names (`ip-192-168-….ec2.internal`).
3. **The pipeline:** in VS Code change `APP_MESSAGE` default in `app/app.py` (e.g. "Hello Strathmore! 👋"), then
   `git commit -am "live demo" && git push`
   Open GitHub → Actions: **Test → Build → Push to ECR & deploy to EKS** (~3–4 min).
   Talk through it *while* it runs: OIDC (no AWS keys stored in GitHub), image tagged with git SHA, namespace-scoped access entry (least privilege).
4. Phones refresh: the new message and SHA version appear. 🎉
5. **Load on EKS:** `make use-eks && make load` → `make watch`. The room watches pods scale on real AWS. `make unload`.

> **Fallback if CI is slow/fails:** `./scripts/eks-deploy.sh demo2 "#2ea44f"`. It does exactly the same steps from the laptop.
> **Fallback if venue internet dies:** stay on the local cluster; show screenshots of the morning's pipeline run.

### 3:05 · Wrap-up (5 min)
- Recap the journey: **code → image → Kubernetes → pipeline → EKS → scale.**
- **Cost & responsibility:** "this EKS setup costs ~$0.30/hour; I tear it all down with one command after the session." Show `scripts/eks-down.sh`.
- Next steps: fork the repo, AWS Skill Builder, AWS Educate, Kubernetes docs, the CKA/CKAD path.
- Hand back to the moderator for **joint Q&A** with Kadima.

---

## Likely questions (short answers)
- **Why Kubernetes vs ECS/App Runner?** Portability and ecosystem; ECS is simpler if you're all-in on AWS. Same container image either way.
- **Why a NAT gateway?** Nodes sit in private subnets. NAT lets them pull images/updates without being reachable from the internet.
- **Why OIDC?** Short-lived credentials issued per run, scoped to this repo's `main` branch. Nothing to leak.
- **What does EKS manage?** The control plane (API server, etcd) across 3 AZs. We manage nodes (managed node group) and workloads.
- **How would you add HTTPS/domain?** AWS Load Balancer Controller + ALB Ingress + ACM certificate + Route 53.

---

## After the session — TEAR DOWN (same day!)
```bash
make eks-check       # 1. see everything that is still running (deletes nothing)
make eks-down        # 2. type "codetocloud" to confirm, wait ~15 min
                     #    deletes: app/NLB → orphaned LBs → EKS + nodes + NAT + VPC → ECR → IAM role
                     #    → GitHub AWS_ROLE_ARN variable → local kubeconfig, then re-checks everything
make eks-check       # 3. (optional) run again later: should say "Nothing to delete"
```
The script ends with **"ALL CLEAN"** or lists exactly what is left and why.
Most common leftover: a NAT gateway still `deleting` → just rerun `make eks-check` in 5 minutes.
`make local-down` frees the laptop. Check *Billing → Bills* the next day for peace of mind.
