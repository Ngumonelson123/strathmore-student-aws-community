# Hands-on Lab — From Code to Cloud

Follow along on your laptop (or Codespace). Every command runs from the **repo root** (`strathmore-student-aws-community/`), not from inside `app/`. Got `path "app" not found`? Run `cd ..` first.
Stuck? Raise your hand or pair with a neighbour. Each lab starts from a working state.

```
  your code ──► container image ──► Kubernetes (kind, on your laptop)
                                         │   same YAML
                                         ▼
     git push ──► GitHub Actions ──► Amazon ECR ──► Amazon EKS  (live demo)
```

---

## Lab 0 — Get the code (2 min)

```bash
git clone https://github.com/Ngumonelson123/strathmore-student-aws-community.git
cd strathmore-student-aws-community
./scripts/check-prereqs.sh
```

## Lab 1 — Containerise the app (5 min)

Look at `app/app.py` (a small Flask app) and `app/Dockerfile`.

```bash
docker build -t codetocloud-app:v1 app        # code -> image
docker run --rm -p 8000:8080 codetocloud-app:v1
```

Open http://localhost:8000. "Served by pod" shows the container ID. Press `Ctrl+C` to stop.

💡 *An image is your app plus everything it needs, packaged once and run anywhere: your laptop, CI, AWS.*

## Lab 2 — Your own Kubernetes cluster, step by step (8 min)

> Fell behind or something broke? `./scripts/local-up.sh` does all of 2a–2e in one go.

**2a · Create a 3-node cluster** (1 control plane + 2 workers, each one a Docker container)
```bash
kind create cluster --config k8s/kind/cluster.yaml
kubectl get nodes
```

**2b · Copy your image into the cluster** (in the cloud, this is a registry like Amazon ECR)
```bash
kind load docker-image codetocloud-app:v1 --name codetocloud
```

**2c · Deploy: "run my app, 2 copies"** (read `k8s/steps/1-deployment.yaml` first)
```bash
kubectl create namespace codetocloud
kubectl apply -f k8s/steps/1-deployment.yaml
kubectl -n codetocloud get pods -o wide
```
The pods are running, but you can't open them in a browser yet. They have no public address.

**2d · Expose it with a Service** (one stable address, load balanced)
```bash
kubectl apply -f k8s/steps/2-service.yaml
kubectl -n codetocloud get svc
```
Open **http://localhost:30080** and watch the **Live cluster map**: different **pods** on different **nodes** answer your requests (the glowing one answered last).

**2e · Get ready for autoscaling**
```bash
./scripts/install-metrics-server.sh
kubectl apply -f k8s/steps/3-hpa.yaml
```

## Lab 3 — Break it: self-healing (3 min)

```bash
kubectl -n codetocloud get pods
kubectl -n codetocloud delete pod <one-pod-name>
kubectl -n codetocloud get pods -w        # Ctrl+C to stop watching
```

Kubernetes notices *actual (1) ≠ desired (2)* and starts a new pod. On the page: the dead pod greys out, a new one joins, and **failed requests stays at 0**.

## Lab 4 — Scale (3 min)

```bash
kubectl -n codetocloud scale deploy/codetocloud --replicas=4
```

Watch new pods pop onto the map. (The autoscaler will bring it back to 2 later. That's expected.)

## Lab 5 — Autoscale under load (5 min)

```bash
./scripts/load-test.sh start
kubectl -n codetocloud get hpa,pods -w
```

CPU goes above the 50% target, so the **HorizontalPodAutoscaler** adds pods (up to 5). Then:

```bash
./scripts/load-test.sh stop
```

## Lab 6 — Ship v2 with zero downtime (5 min)

Keep the browser open, then:

```bash
./scripts/local-release.sh v2 "#2ea44f"
```

The page turns **green** pod by pod (`maxUnavailable: 0`, so there's no downtime). Changed your mind?

```bash
kubectl -n codetocloud rollout undo deploy/codetocloud
```

**Your turn:** release `v3` in your favourite colour, e.g. `./scripts/local-release.sh v3 "#8250df"`.

## Lab 7 — To the cloud ☁️ (demo, watch on screen)

The facilitator deploys the **same manifests** to Amazon EKS via a GitHub Actions pipeline.
Scan the QR code. Your phone is now a user of the cloud app. Notice the EKS node names.

What changed between your laptop and AWS? Only `k8s/overlays/eks`:

| | Laptop | AWS |
|---|---|---|
| Cluster | kind | Amazon EKS (managed control plane, EC2 nodes in private subnets) |
| Image | built locally, `kind load` | built by CI, stored in Amazon ECR |
| Traffic in | NodePort `localhost:30080` | Network Load Balancer (public URL) |
| Deploy | you run a script | `git push`, then GitHub Actions deploys (OIDC, no keys) |

## Bonus — Push your image to *your* ECR (needs an AWS account)

```bash
./scripts/ecr-push.sh            # creates repo, logs in, builds, pushes
./scripts/ecr-push.sh cleanup    # delete it when you're done
```

## Clean up your laptop

```bash
./scripts/local-down.sh
```

## Keep going

- Read `.github/workflows/pipeline.yml`: a real test → build → push → deploy pipeline
- Read `infra/eks/cluster.yaml`: the whole EKS cluster in ~40 lines
- Fork the repo and get the pipeline running in your own AWS account (see README)
