# 🎤 Stage Script — follow this line by line

**Rule:** you type the *exact same commands* as the students (shown on screen big). Never type something they can't copy.
Every step has: 🗣 **SAY** · ⌨️ **TYPE** · 👀 **EXPECT** · 🆘 **IF STUCK**

Keep open: this file (your laptop/phone) · terminal (big font) · browser · GitHub repo page.

> **Golden rule for not getting stranded:** *the demo never waits for the slowest laptop.* Anyone stuck → "pair with your neighbour, or just watch, it's all in the LAB-GUIDE, you can redo it at home." Then move on.

---

## ⏱ 2:25 — Opening (3 min)

🗣 SAY
> "Kadima showed you *where* apps live on AWS. In the next 40 minutes we'll take one app from code, to a container, to Kubernetes on your laptop, and then to Amazon EKS with a pipeline that deploys on every git push. Follow along if your laptop is ready. If not, pair with a neighbour. You lose nothing, everything is in the repo."

Show on screen:
```
github.com/Ngumonelson123/strathmore-student-aws-community
```

⌨️ TYPE
```bash
git clone https://github.com/Ngumonelson123/strathmore-student-aws-community.git
cd strathmore-student-aws-community
./scripts/check-prereqs.sh
```
👀 EXPECT: green ✔ lines and **"You're ready for the workshop! 🎉"**

🗣 SAY: *"Hands up if you got the green 'ready' message."* (Quick count to see how many are following.)

🆘 IF STUCK
| They see | Tell them |
|---|---|
| `docker ... not running` / `Cannot connect to the Docker daemon` | "Open Docker Desktop, wait for 'running', rerun." |
| `kind not found` / `kubectl not found` | "Use Codespaces: on the repo page click **Code → Codespaces → Create**." (takes ~3 min) |
| Windows: `./scripts/... not recognized` | "Use **Git Bash** or WSL, not PowerShell." |
| `port 30080 is in use` | "You already have a cluster from home. Fine, skip ahead." |

---

## ⏱ 2:28 — Lab 1: Containers (6 min)

🗣 SAY
> "Step one: package the app. Here's the code."

Open `app/app.py` and scroll briefly: *"A small Python Flask app. It tells us which machine served each request. Remember that, it's how we'll *see* Kubernetes working."*

Open `app/Dockerfile` and walk it top to bottom:
> "Start from Python, install dependencies **first** so Docker caches that layer, copy the code, run as a **non-root user**. This file is the recipe; the image is the meal."

⌨️ TYPE
```bash
docker build -t codetocloud-app:v1 app
docker run --rm -p 8000:8080 codetocloud-app:v1
```
👀 EXPECT: gunicorn log lines `Listening at: http://0.0.0.0:8080`. Open **http://localhost:8000**: an orange card, "Served by pod" shows a random container ID.

🗣 SAY
> "This exact image will run on my laptop, in GitHub's CI and on AWS. Build once, run anywhere."

⌨️ TYPE: `Ctrl + C` to stop.

🆘 IF STUCK
| They see | Tell them |
|---|---|
| Build is slow / stuck at `pip install` | Wi-Fi. "Let it run, watch my screen meanwhile." |
| `port is already allocated` on 8000 | "Use `-p 8001:8080` and open localhost:8001." |

---

## ⏱ 2:34 — Lab 2: Kubernetes on your laptop (6 min)

🗣 SAY
> "One container is nice. But what if it crashes? Or 10,000 students visit? That's Kubernetes' job. We'll run a **real 3-node Kubernetes cluster** inside Docker with a tool called kind."

⌨️ TYPE
```bash
./scripts/local-up.sh
```
👀 EXPECT: 5 blue steps `1/5 … 5/5`, then a pod table with **2 pods on 2 different worker nodes**, and **"App is live at http://localhost:30080"**.
(Yours is pre-warmed, so it finishes in ~20 s.)

🗣 SAY *while theirs run* (first time can take 3–5 min):
> "This script: creates the cluster, builds the image, loads it into the cluster, installs metrics-server for autoscaling, and applies our YAML."

Open **http://localhost:30080**. Point at the bars:
> "Two pods, on two different nodes. Every second the page asks 'who are you?' and the **Service** sends the request to a different pod. That's load balancing."

⌨️ TYPE
```bash
kubectl get nodes
kubectl -n codetocloud get pods -o wide
```
👀 EXPECT: 3 nodes `Ready`; 2 pods `Running` with different `NODE`.

Open `k8s/base/deployment.yaml`:
> "We don't tell Kubernetes *how*, we tell it *what we want*: 2 replicas, this image, check `/healthz` to know it's alive, give it this much CPU. Kubernetes makes reality match. That's **desired state**."

🆘 IF YOUR two pods show the same NODE: run `kubectl -n codetocloud rollout restart deploy/codetocloud`. (Spread rules apply when pods are created; scale-down never rebalances. You can even say that out loud: it's a real-world lesson.)

🆘 IF STUCK
| They see | Tell them |
|---|---|
| Stuck at `Ensuring node image` | Downloading ~1 GB on venue Wi-Fi. "Leave it running, watch my screen, it'll catch up." |
| `failed to bind host port ... 30080` | `./scripts/local-down.sh` then rerun |
| Laptop freezes | "Delete the last `- role: worker` line in `k8s/kind/cluster.yaml`, run `./scripts/local-down.sh`, then `local-up.sh` again." Or pair up. |

---

## ⏱ 2:40 — Lab 3: Break it 💥 (3 min)

🗣 SAY
> "Let's be mean. I'll kill a pod. Keep your eyes on the browser."

⌨️ TYPE
```bash
kubectl -n codetocloud get pods
kubectl -n codetocloud delete pod <paste-one-pod-name>
kubectl -n codetocloud get pods
```
👀 EXPECT: `delete` takes ~2 s to return (stay quiet, don't talk over it), then a **new pod name** with AGE `2s`. Point at that AGE: it's your punchline. The browser never showed an error and a new name appears in the bars.

🗣 SAY
> "Kubernetes saw 1 running, wanted 2, and started a new one in seconds. Nobody got paged at 3 AM. That's **self-healing**."

---

## ⏱ 2:43 — Lab 4: Scale (2 min)

⌨️ TYPE
```bash
kubectl -n codetocloud scale deploy/codetocloud --replicas=4
kubectl -n codetocloud get pods -o wide
```
👀 EXPECT: 4 pods for **~20 seconds**, then back to **2**. The autoscaler (HPA) undoes it.

🗣 SAY **before** you press Enter (so it's a lesson, not a "bug"):
> "One command, four copies. But watch: in a few seconds two will disappear. We have an autoscaler that owns this number, and it says traffic is low, so 2 is enough. Once an HPA manages a Deployment, *it* decides the replica count, not you. Let's see it go the other way."

---

## ⏱ 2:45 — Lab 5: Autoscaling (5 min)

🗣 SAY
> "We set a rule in `k8s/base/hpa.yaml`: keep average CPU at 50%, between 2 and 5 pods. Now let's attack our own app."

⌨️ TYPE
```bash
./scripts/load-test.sh start
kubectl -n codetocloud get hpa,pods -w
```
👀 EXPECT (wait ~60 s, keep talking):
- `cpu: <unknown>/50%` → then `cpu: 120%/50%` (number varies)
- REPLICAS climbs **→ 5**, new pods `ContainerCreating` → `Running`

🗣 SAY *while waiting*:
> "metrics-server measures CPU every few seconds. The **HorizontalPodAutoscaler** sees we're above 50% and adds pods. On AWS this is how you survive results day or a ticket sale."

⌨️ TYPE: `Ctrl + C`, then
```bash
./scripts/load-test.sh stop
```
🗣 SAY: *"It'll scale back to 2 in a minute or so. You only pay for what you use."*

🆘 IF the HPA shows `<unknown>` for more than 90 s: *"metrics-server is still warming up."* Move on to Lab 6 and come back to `kubectl -n codetocloud get hpa` later.

---

## ⏱ 2:50 — Lab 6: Ship v2 with zero downtime (4 min)

🗣 SAY
> "New feature day. Keep your eyes on the browser. It's orange now. Watch it go green **without a single error**."

⌨️ TYPE
```bash
./scripts/local-release.sh v2 "#2ea44f"
```
👀 EXPECT: the browser turns **green pod by pod**, version shows `v2`. The terminal ends with `successfully rolled out` and a history table: `1 release v1 (initial)` / `2 release v2`. Takes ~30 s: let them watch the colour flip.

🗣 SAY
> "Rolling update: Kubernetes starts one new pod, waits until it's healthy, then removes an old one. We never go below full capacity."

> "Oops, the boss hates green."

⌨️ TYPE
```bash
kubectl -n codetocloud rollout undo deploy/codetocloud
```
👀 EXPECT: back to **orange v1** (~25 s). Optional flourish: `kubectl -n codetocloud rollout history deploy/codetocloud` shows `3 release v1 (initial)`. *"Kubernetes even recorded the rollback."*

🗣 SAY: *"Bad deploy? One command. Your turn: release v3 in your favourite colour."* (Show the line in LAB-GUIDE.)

---

## ⏱ 2:54 — Lab 7: To the cloud ☁️ (12 min) — students watch

🗣 SAY
> "Everything you just did on your laptop now runs on **Amazon EKS**, with the **same YAML**. Only one small folder changes."

**Step A: switch to AWS**
⌨️ TYPE
```bash
kubectl config use-context eks-codetocloud
kubectl get nodes -o wide
```
👀 EXPECT: 2 nodes named `ip-192-168-….ec2.internal`, `Ready`.
🗣 *"These are real EC2 instances in private subnets across two Availability Zones, the architecture Kadima described."*

**Step B: QR code on screen.** 🗣 *"Scan it. Your phone is now a user of our cloud app."*
(Point out: EKS node names on the phones and the bars moving.)

**Step C: show the AWS console** (tabs pre-opened): EKS → cluster → Compute · ECR → repository images · EC2 → Load Balancers.

**Step D: the pipeline (the wow moment)**
🗣 *"Now I change one line of code and do nothing but `git push`."*

In VS Code: `app/app.py` line 19 (`APP_MESSAGE`), change the message to `"Hello Strathmore! 👋"`.

⌨️ TYPE
```bash
git commit -am "Hello Strathmore"
git push
```
Open GitHub → **Actions** tab → the running workflow.

🗣 SAY *while it runs (only ~70 s, so keep it tight: ~20 s per job), point at each job as it turns green*:
> "**1 Test**: the unit tests run. If they fail, nothing ships.
> **2 Build**: the image is built and smoke-tested.
> **3 Deploy**: GitHub logs into AWS with **OIDC**. There are no passwords or keys stored in GitHub; AWS issues a 1-hour credential only to this repo's main branch. It pushes the image to **ECR**, tagged with the commit ID, and rolls it out to **EKS** with zero downtime."

👀 EXPECT: 3 green ticks in ~70 s; ~10 s later the phones show **"Hello Strathmore! 👋"** and the version = commit SHA. Tell the room beforehand: *"keep the page open and watch it change by itself."*

**Step E: autoscale on AWS**
⌨️ TYPE
```bash
./scripts/load-test.sh start
kubectl -n codetocloud get hpa,pods -w
```
👀 EXPECT: pods 2 → 5 on EKS, spread across nodes. Then `Ctrl + C` and `./scripts/load-test.sh stop`.

🆘 IF STUCK
| Problem | Do this (calmly: "this is why we have fallbacks") |
|---|---|
| Pipeline fails or is slow > 3 min | `./scripts/eks-deploy.sh demo "#2ea44f"`: same steps from my laptop |
| Phones can't load the URL | Show it in your browser; venue Wi-Fi may block it, so use mobile data |
| `kubectl` to EKS errors / times out | `aws eks update-kubeconfig --name codetocloud --region us-east-1 --alias eks-codetocloud` |
| Internet is completely down | Stay local: "here's the pipeline I ran this morning" (screenshots in your slides) |

---

## ⏱ 3:06 — Wrap-up (4 min)

🗣 SAY
> "Today: **code → container → Kubernetes → self-healing → autoscaling → zero-downtime releases → a pipeline to Amazon EKS.**
> One responsibility lesson: this EKS setup costs about 30 US cents an hour, so after this session I delete everything with **one script**, `eks-down.sh`. Always clean up your cloud.
> The repo is yours: fork it, break it, run it in your own account. Next steps: AWS Skill Builder, AWS Educate, Kubernetes docs, then CKAD."

⌨️ TYPE (back to local so nothing surprises you in Q&A)
```bash
kubectl config use-context kind-codetocloud
```

Hand over: *"Kadima and I will take your questions."*

---

## ✂️ Running late? Cut in this order
1. Lab 4 (scale): fold into Lab 5
2. Step E (autoscale on AWS): you already showed it locally
3. Lab 3 (break it): say it, don't do it
**Never cut:** Lab 6 (rollout) and Step D (git push → EKS). Those are the highlights.

## 🧯 Panic buttons
| Situation | Command |
|---|---|
| Local app broken / messy | `./scripts/local-up.sh` (re-applies everything, ~20 s) |
| Total local mess | `./scripts/local-down.sh && ./scripts/local-up.sh` (~2 min, talk meanwhile) |
| Load generators still running | `./scripts/load-test.sh stop` |
| Wrong cluster | `kubectl config current-context` → `use-context kind-codetocloud` or `eks-codetocloud` |
| Forgot the EKS URL | `kubectl -n codetocloud get svc codetocloud` (EXTERNAL-IP column) |
| Your laptop dies | Open the repo in **Codespaces** from any laptop, then run `local-up.sh` |
