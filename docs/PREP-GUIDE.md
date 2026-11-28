# Preparation Guide — "From Code to Cloud" (Cloud Infrastructure breakout)

**AWS Student Community Day · Strathmore University · 2:00 – 3:20 PM**
DevOps & Kubernetes practical, led by Nelson Ngumo

In the hands-on part you will **containerise a web app, run it on your own Kubernetes cluster, scale it, break it, heal it and ship a new version with zero downtime.** Then we take the *same app and the same files* to **Amazon EKS** live, and the whole room uses it from their phones.

Please spend **20–30 minutes** on this guide before the session. Venue Wi-Fi is shared by everyone, so downloading tools at home makes a big difference.

---

## Option A — Install on your laptop (recommended)

**Laptop:** Windows 10/11, macOS or Linux · **8 GB RAM recommended** (4 GB works with the low-RAM tip below) · ~10 GB free disk.

| Tool | Why | Install |
|---|---|---|
| **Git** | get the workshop code | https://git-scm.com/downloads |
| **Docker Desktop** (Win/Mac) or **Docker Engine** (Linux) | build & run containers | https://docs.docker.com/get-docker/ |
| **kubectl** | talk to Kubernetes | https://kubernetes.io/docs/tasks/tools/ |
| **kind** | a real Kubernetes cluster inside Docker | https://kind.sigs.k8s.io/docs/user/quick-start/#installation |
| **VS Code** (or any editor) | read/edit the code | https://code.visualstudio.com/ |

Quick installs:

```bash
# macOS (Homebrew)
brew install git kubectl kind && brew install --cask docker

# Windows (PowerShell as admin) — install Docker Desktop separately, enable the WSL 2 backend
winget install Git.Git Kubernetes.kubectl Kubernetes.kind

# Linux
# Docker: https://docs.docker.com/engine/install/  then:
curl -Lo kind https://kind.sigs.k8s.io/dl/v0.29.0/kind-linux-amd64 && sudo install kind /usr/local/bin/
curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" && sudo install kubectl /usr/local/bin/
```

> **Windows users:** run the workshop commands in **Git Bash** or **WSL (Ubuntu)**, not plain PowerShell — the helper scripts are bash.

### Then do the dry run at home (this downloads ~1 GB once)

```bash
git clone https://github.com/Ngumonelson123/strathmore-student-aws-community.git
cd strathmore-student-aws-community
./scripts/check-prereqs.sh      # everything should be ✔
./scripts/local-up.sh           # creates your cluster + deploys the app (~3-5 min first time)
```

Open **http://localhost:30080**. If you see the orange "Hello, AWS Student Community Day!" page, **you're ready** 🎉

Free up your laptop until the session with `./scripts/local-down.sh`. The images stay cached, so the session will be fast.

**Low on RAM?** Open `k8s/kind/cluster.yaml` and delete the last `- role: worker` line.

---

## Option B — No installs: GitHub Codespaces (browser only)

Can't install software, or your laptop is low on resources? Use a free cloud dev environment:

1. Create/sign in to a **GitHub account** (free personal accounts include monthly Codespaces hours).
2. Open https://github.com/Ngumonelson123/strathmore-student-aws-community
3. Click **Code → Codespaces → Create codespace on main**.
4. Wait ~3 minutes, then in the terminal run `./scripts/check-prereqs.sh`.

Everything (Docker, kubectl, kind, AWS CLI) is pre-installed. Port 30080 opens in a browser tab automatically when the app runs.

---

## AWS account — optional

**You do NOT need an AWS account for the hands-on lab.** The Amazon EKS deployment is done live by the facilitator and you'll interact with it from your phone.

If you **already have** an AWS account and want an extra challenge (pushing your own image to Amazon ECR):

- Install the **AWS CLI v2**: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
- Configure credentials: `aws configure` (an IAM user with ECR permissions) or `aws sso login`
- Check it: `aws sts get-caller-identity`
- Cost: a few cents at most, and we show you how to delete it afterwards.

⚠️ **Never** create an AWS account just for this workshop under time pressure, and **never** share access keys or paste them into chats or code.

---

## Bring on the day

- Laptop **fully charged** + charger (sockets are limited)
- Your phone (to scan the live-demo QR code)
- Your GitHub login (needed for Codespaces)

## Something not working?

| Problem | Fix |
|---|---|
| `Cannot connect to the Docker daemon` | Start Docker Desktop and wait until it says "running" |
| `port 30080 already in use` | Another app is using it. Stop it, or run `./scripts/local-down.sh` and retry |
| kind fails on Windows | Make sure Docker Desktop uses the **WSL 2** backend |
| Laptop very slow | Use a single worker (see above) or Option B |
| Still stuck | Come 10 minutes early and we'll help, or pair with a neighbour |

See you there! 🚀
