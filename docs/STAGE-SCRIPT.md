# 🎤 Stage Script — follow this line by line

**Rule:** you type the *exact same commands* as the students (shown big on screen). Never type something they can't copy.

Each step has:
- 🗣 **BEFORE**: set up what is about to happen (so they know what to watch)
- ⌨️ **TYPE**: the command
- 🗣 **WHILE**: what to say while it runs (no dead silence)
- 👀 **EXPECT**: what should appear (your "it worked" check)
- 🗣 **AFTER**: explain what just happened, in plain language
- 🆘 **IF STUCK**: one-line fixes

Keep open: this file (laptop/phone) · terminal (big font, already `clear`ed) · browser · GitHub repo page · AWS console tabs.

> **Golden rule:** *the demo never waits for the slowest laptop.* Anyone stuck: "pair with your neighbour or just watch. Everything is in the LAB-GUIDE, so you can redo it at home." Then move on.
>
> **Pace yourself:** speak slower than feels natural. Pause after every punchline. Ask a question every ~5 minutes.

---

## ☁️ BEFORE the session: prepare AWS (start ~12:00, NOT on stage)

Lab 7 needs a running EKS cluster and a working pipeline. Creating them takes ~25 minutes, so it's done **before** you go on stage. On stage you only *switch* to AWS.

**Order matters. Don't start with the OIDC script**: it grants GitHub access *into* the EKS cluster, so the cluster must exist first.

| # | Do this | Command | Time | Done when you see |
|---|---|---|---|---|
| 1 | Create ECR + EKS (VPC, 2 nodes, metrics-server) | `make eks-up` | ~20 min | `✔ EKS is ready` and 2 nodes `Ready` |
| 2 | Let GitHub deploy (OIDC role + EKS access + GitHub variables) | `./scripts/github-oidc-setup.sh Ngumonelson123/strathmore-student-aws-community` | ~1 min | `✔ GitHub variables set` |
| 3 | First deploy through the pipeline | GitHub → **Actions** → *code-to-cloud* → **Run workflow** (or push any commit) | ~1.5 min | 3 green ticks |
| 4 | Get the public URL + make the QR code | `make use-eks && make eks-url` | — | URL opens the app with the orange **Amazon EKS** badge (a new NLB needs 2–3 min) |
| 5 | Pre-open console tabs for Step C | EKS → cluster → Compute · ECR → repository · EC2 → Load Balancers | — | — |
| 6 | Screenshot the green pipeline run | (offline fallback) | — | — |
| 7 | Reset the laptop demo, so you create the cluster live in step 2a | `./scripts/local-down.sh` | ~10 s | `kind get clusters` shows *No kind clusters found* (EKS keeps running, that's correct) |

> 💡 The URL changes every time the cluster is recreated, so make the QR code **after** step 4, never earlier.
> 💡 Check anytime what exists on AWS (deletes nothing): `make eks-check`

---

## ⏱ 2:25 — Opening (3 min)

🗣 **BRIDGE FROM KADIMA**
> "Thank you, Kadima. So Kadima has shown us *where* applications live on AWS: the VPCs, the subnets, the compute, the load balancers. That's the land and the buildings.
>
> My job for the next 40 minutes is to show you *how your code actually gets there*, and how it stays alive when things go wrong or when thousands of users show up at once.
>
> We'll take **one small app** on a journey: from code on a laptop → into a **container** → onto **Kubernetes** on your own laptop → and finally onto **Amazon EKS** in the cloud, deployed automatically every time I do a `git push`.
>
> The best part: you're not just watching. If your laptop is set up, follow along with me. If it isn't, no stress. Pair with the person next to you, or just watch. Everything is in the repo and you can redo it all at home tonight."

Show on screen:
```
github.com/Ngumonelson123/strathmore-student-aws-community
```

🗣 **BEFORE**
> "First, let's get the code and check our tools. I wrote a small script that checks everything for you: Docker, kubectl, kind."

⌨️ **TYPE**
```bash
git clone https://github.com/Ngumonelson123/strathmore-student-aws-community.git
cd strathmore-student-aws-community
./scripts/check-prereqs.sh
```

👀 **EXPECT**: green ✔ lines and **"You're ready for the workshop! 🎉"**

🗣 **AFTER**
> "Hands up if you got the green 'You're ready' message. 🙌 Nice. And if you got a red cross, keep your hand up for a second… Okay, look at the person next to you: you're now a team. 😄 We'll fix things as we go."

*(Quick count tells you how many are following. Don't stop to debug individual laptops.)*

🆘 **IF STUCK**
| They see | Tell them |
|---|---|
| `docker ... not running` / `Cannot connect to the Docker daemon` | "Open Docker Desktop, wait for 'running', rerun." |
| `kind not found` / `kubectl not found` | "Use Codespaces: on the repo page click **Code → Codespaces → Create**." (takes ~3 min) |
| Windows: `./scripts/... not recognized` | "Use **Git Bash** or WSL, not PowerShell." |
| `port 30080 is in use` | "You already have a cluster from home. Fine, skip ahead." |

---

## ⏱ 2:28 — Lab 1: Containers (6 min)

🗣 **BEFORE: the problem**
> "Let me start with a question. Who here has ever said, or heard someone say, *'but it works on my machine!'*? 🙋
>
> That's the problem containers solve. Your app works on your laptop because your laptop has the right Python version, the right libraries, the right settings. Move it to a server and something is different, and it breaks.
>
> A **container** packages your app **together with everything it needs**: the language runtime, the libraries, the config, into one sealed box. Think of a shipping container: the ship doesn't care if it's carrying phones or mangoes, it just moves boxes. Docker, Kubernetes and AWS just move our boxes."

Open `app/app.py` and scroll slowly:
> "This is our app. It's a small Python web app using Flask, about 100 lines. Nothing fancy. But it has one special trick: **every response tells you which machine served it**, the *pod name* and the *node name*. Remember that. It's how we'll literally *see* Kubernetes working in a few minutes.
>
> It also has a `/healthz` endpoint (*'am I alive?'*) and a `/load` endpoint that burns CPU on purpose. We'll use that one to stress-test it later. 😈"

Open `app/Dockerfile` and walk it **line by line**:
> "This file is the **recipe** for our container.
> - `FROM python:3.12-slim`: start from a small official Python image. We don't build from scratch.
> - `COPY requirements.txt` then `pip install`: install the libraries **first**. Why first? Because Docker caches every step. If I only change my code, Docker reuses this layer and the build takes seconds, not minutes.
> - `COPY app.py`: now copy our code.
> - `useradd` and `USER 10001`: we **don't run as root**. If someone ever hacks the app, they land in a powerless user account. That's a basic security habit.
> - `CMD gunicorn …`: the command that starts the app.
>
> The Dockerfile is the recipe. The **image** we build from it is the cooked meal, ready to serve anywhere."

🗣 **BEFORE TYPING**
> "Two commands. `docker build` turns the recipe into an image. `docker run` starts a container from that image."

⌨️ **TYPE**
```bash
docker build -t codetocloud-app:v1 app
docker run --rm -p 8000:8081 codetocloud-app:v1
```

🗣 **WHILE**: mine builds in ~2 s (cached), theirs in 10–60 s
> "See how fast mine was? That's the layer cache I just mentioned. I've built this before, nothing changed, so Docker reused every layer. Yours is doing it for the first time, so give it a moment.
>
> While it builds, look at `-p 8000:8081`. The app listens on port **8081 inside** the container. The container is like its own little computer. `-p 8000:8081` opens a door: port **8000 on your laptop** goes to port 8081 inside the box."

👀 **EXPECT**: `Listening at: http://0.0.0.0:8081`. ⚠️ **Don't click that link**: it's inside the container. Open **http://localhost:8000**: an orange card, "Served by pod" shows a random ID.

🗣 **AFTER**
> "Open **localhost:8000**, not 8081. The log says 8081 because that's *inside* the box, remember the door. 🙂
>
> You should see the dashboard. Top right, the badge says **'Docker · single container'**: the app works out by itself where it's running. In the **Live cluster map** there's exactly **one** box, because we're not on Kubernetes yet. It's just one lonely container, and its name is the container ID.
>
> Here's the key idea: **this exact image** will run on my laptop, inside GitHub's servers when we test it, and on AWS. Same box, everywhere. **Build once, run anywhere.**"

⌨️ **TYPE**: `Ctrl + C` to stop, then check it's really gone:
```bash
docker ps
```

👀 **EXPECT**: an empty list (just the header line), or only unrelated containers.

🗣 **AFTER**
> "`Ctrl + C` stopped the app, and because we started it with `--rm`, Docker also **deleted the container**. Nothing is left running. But the **image** is still there, the recipe's cooked meal, ready for the next step:"

```bash
docker images codetocloud-app
```

> "That image is exactly what we'll hand to Kubernetes next."

🆘 **If a container is still running** (someone ran it with `-d`, or closed the terminal): `docker ps`, then `docker stop <container-id>`. Students who get `port is already allocated` on 8000 in a re-run have one of these left over.

🗣 **BRIDGE**
> "Now, one container is nice. But what happens if it crashes at 3 AM? Who restarts it? What if 10,000 students hit it on results day? One container can't handle that. We need something to **manage** our containers. That's Kubernetes."

🆘 **IF STUCK**
| They see | Tell them |
|---|---|
| Build is slow / stuck at `pip install` | Wi-Fi. "Let it run, watch my screen meanwhile." |
| `port is already allocated` on 8000 | "Use `-p 8001:8081` and open localhost:8001." |
| `ERR_CONNECTION_REFUSED` on `0.0.0.0:8081` | They clicked the link in the log. "That address is *inside* the container. Open **localhost:8000**." |
| Page doesn't load / "connection refused" | They opened the wrong port or swapped the numbers. "`-p` is **laptop : container**. Open the **left** number, `localhost:8000`. The right number must stay **8081**, where the app listens." |
| `path "app" not found` | They're inside the `app/` folder. "Type `cd ..` and run it again." Every command runs from the repo root. |

---

## ⏱ 2:34 — Lab 2: Kubernetes on your laptop, step by step (8 min)

🗣 **BEFORE: what Kubernetes is**
> "**Kubernetes** (people write it K-8-s, because there are 8 letters between the K and the s) is a system that runs and babysits containers across many machines.
>
> The best way to think about it: Kubernetes is like a **very strict restaurant manager**. You don't tell the manager *how* to do things. You say *'I want 2 waiters on the floor at all times.'* If a waiter goes home sick, the manager calls in another one, immediately, without asking you. That's what Kubernetes does with our containers.
>
> In real life, Kubernetes runs on many servers. Today, we'll run a **real Kubernetes cluster with 3 nodes, right on your laptop**, using a tool called **kind**, which stands for *Kubernetes IN Docker*. Each 'server' is actually a Docker container. Same Kubernetes as in production, just tiny."

> **Two ways to run this lab:**
> - **Step by step (you, on stage):** steps 2a–2e below, one concept per command.
> - **Catch-up (students who fall behind):** `./scripts/local-up.sh` runs all of 2a–2e in one go, with the same result.
>
> 🗣 Say this once, at the start: *"I'll go step by step so you see every piece. If you fall behind, run `./scripts/local-up.sh` and it does all of it for you."*
>
> ⚙️ **Before going on stage:** run `./scripts/local-down.sh`, so you can create the cluster live in 2a. (It takes ~1 min with images cached.)

### 2a · Create the cluster

⌨️ **TYPE**
```bash
kind create cluster --config k8s/kind/cluster.yaml
kubectl get nodes
```

🗣 **WHILE** (~1 min for you, 3–5 min for students the first time)
> "Open `k8s/kind/cluster.yaml` with me. It's tiny: one **control-plane** node, the brain that makes decisions, and two **worker** nodes, the muscles that run our app. And this `extraPortMappings` part says: port **30080** on the cluster is reachable on **your laptop**. Remember 30080, we'll need it in a minute.
>
> If yours is stuck on *'Ensuring node image'*, it's downloading about 1 GB over the Wi-Fi. Let it run and watch my screen."

👀 **EXPECT**: `codetocloud-control-plane`, `codetocloud-worker`, `codetocloud-worker2`, all `Ready`.

🗣 **AFTER**
> "Three nodes, all Ready. That's a real Kubernetes cluster, the same software that runs on AWS, living inside Docker on my laptop."

### 2b · Give the cluster our image

⌨️ **TYPE**
```bash
kind load docker-image codetocloud-app:v1 --name codetocloud
```

🗣 **AFTER**
> "Remember the image we built in Lab 1? Kubernetes nodes can't see my laptop's Docker images. They're separate machines. In the cloud, we push images to a **registry** like Amazon ECR and the nodes download from there. Locally, `kind load` just copies the image straight into each node. Same idea, no internet needed."

### 2c · Deploy: "run my app, 2 copies"

⌨️ **TYPE**
```bash
kubectl create namespace codetocloud
kubectl apply -f k8s/steps/1-deployment.yaml
kubectl -n codetocloud get pods -o wide
```

🗣 **BEFORE you press Enter on the apply**: open `k8s/steps/1-deployment.yaml` and walk it
> "This is the most important idea of today, so listen carefully:
>
> **We don't tell Kubernetes *how* to do things. We tell it *what we want*.** This is called **desired state**.
> - `replicas: 2`: 'I want 2 copies running. Always.'
> - `image: codetocloud-app:v1`: 'Run the container we just built.'
> - `resources:`: 'Each copy gets this much CPU and memory, no more.' So one greedy app can't starve the others.
> - `readinessProbe` and `livenessProbe`: Kubernetes keeps poking `/readyz` and `/healthz`. *'Are you ready for customers? Are you still alive?'* If the app stops answering, Kubernetes restarts it.
> - `topologySpreadConstraints`: 'Spread my pods across different nodes.'
>
> A **namespace** is just a folder, so our app's things stay together."

👀 **EXPECT**: 2 pods go `ContainerCreating` → `Running` (~10 s; rerun `get pods` if needed), on **different** worker nodes.

🗣 **AFTER**
> "Two pods, on **different workers**. If one machine dies, the other still serves users. Don't put all your eggs in one basket.
>
> But try opening the app in your browser now… nothing. Why? Our pods are running, but they're **inside** the cluster, with private IPs that change every time a pod restarts. Users need **one stable address**. That's the next step."

### 2d · Expose it: one address, load balanced

⌨️ **TYPE**
```bash
kubectl apply -f k8s/steps/2-service.yaml
kubectl -n codetocloud get svc
```

🗣 **BEFORE**: show `k8s/steps/2-service.yaml`
> "A **Service** is one stable address in front of all our pods. It finds them by their label, `app: codetocloud`, so it doesn't care how many pods there are or where they live. `nodePort: 30080` is the door we opened when we created the cluster."

👀 **EXPECT**: `codetocloud   NodePort   …   80:30080/TCP`

Open **http://localhost:30080** and point at the **Live cluster map**.

🗣 **AFTER: load balancing**
> "**Now** open **localhost:30080**. 🎉 First, look at the badge top right: it now says **'Kubernetes · kind on a laptop'**. Same image as Lab 1, but now Kubernetes is running it.
>
> Now the **Live cluster map**. Your browser asks the app *'who are you?'* about once a second. Every answer says which **pod** replied and which **node** it runs on, and the page draws what it learns. The little dot flying from 'You' to the 'K8s Service' is each request. The pod that **glows** and says **'you'** answered your last request. Watch it jump between the two pods.
>
> That's the **Service** load balancing: the receptionist sending each customer to whichever waiter is free."

### 2e · Prepare for autoscaling

⌨️ **TYPE**
```bash
./scripts/install-metrics-server.sh
kubectl apply -f k8s/steps/3-hpa.yaml
```

🗣 **AFTER**
> "Two last pieces, which we'll use in a few minutes. **metrics-server** is a cluster add-on that measures how much CPU each pod uses. The **HorizontalPodAutoscaler** reads those numbers and adds or removes pods. We installed it now because it needs a minute to collect data. Let's test the promise Kubernetes made us first."

🆘 **IF YOUR two pods show the same NODE**: run `kubectl -n codetocloud rollout restart deploy/codetocloud`. (Spread rules apply when pods are created; scale-down never rebalances. You can say that out loud: it's a real-world lesson.)

🆘 **IF STUCK**
| They see | Tell them |
|---|---|
| Stuck at `Ensuring node image` | Downloading ~1 GB on venue Wi-Fi. "Leave it running, watch my screen, it'll catch up." |
| `failed to bind host port ... 30080` | A cluster already exists. `./scripts/local-down.sh`, then redo 2a |
| `node(s) already exists for a cluster with the name "codetocloud"` | They already created it (e.g. at home). Skip 2a, continue at 2b |
| `namespaces "codetocloud" already exists` | Fine, ignore it, keep going |
| Pods stuck in `ErrImageNeverPull` / `ErrImagePull` | They skipped 2b. Run the `kind load` command, then `kubectl -n codetocloud delete pods --all` |
| Behind / anything else broken | `./scripts/local-up.sh` does 2a–2e in one go |
| Laptop freezes | "Delete the last `- role: worker` line in `k8s/kind/cluster.yaml`, run `./scripts/local-down.sh`, then `local-up.sh` again." Or pair up. |

---

## ⏱ 2:40 — Lab 3: Break it 💥 — self-healing (3 min)

🗣 **BEFORE**
> "Kubernetes promised us 2 copies, always. Let's see if it keeps its promise. I'm going to be mean and **kill one of our pods**. Imagine the server it was running on just caught fire. 🔥
>
> Keep one eye on the **browser**, especially the **'failed requests'** counter. It's green and at **zero**. If our app goes down, that number turns red. Let's see."

⌨️ **TYPE**
```bash
kubectl -n codetocloud get pods
kubectl -n codetocloud delete pod <paste-one-pod-name>
kubectl -n codetocloud get pods
```

👀 **EXPECT**: `delete` takes ~2 s to return. **Stay quiet, let the room watch.** Then a **new pod name** with AGE `2s`. On the page: the dead pod greys out with a ✕, a **'💀 Pod stopped answering'** toast, then **'🟢 New pod joined'**, and **failed requests stays at 0**. (The 💀 toast comes ~8 s later: the page waits to be sure.)

🗣 **AFTER**: point at the AGE column
> "Look at the AGE column: **two seconds**. That pod didn't exist two seconds ago.
>
> Here's what happened: Kubernetes looked at reality, **1 pod running**, compared it with our file, **2 pods wanted**, saw the difference, and immediately started a new one. And the page? Look at **failed requests: still zero, still green**. While the new pod was starting, the Service just sent all traffic to the surviving pod. On the map you can see the dead pod greyed out and the new one that replaced it.
>
> In the old days, a crashed server meant someone's phone ringing at 3 AM. Here, nobody even noticed. That's called **self-healing**, and it's one of the main reasons companies use Kubernetes."

🗣 **CHECK-IN**
> "Quick question for the room: what do you think happens if I delete **both** pods at the same time?" *(Let them answer.)* "Exactly: Kubernetes recreates both. There would be a few seconds of downtime, which is why in production we run more copies, on more machines, in more data centres."

---

## ⏱ 2:43 — Lab 4: Scale (2 min)

🗣 **BEFORE**: say this **before** pressing Enter so it's a lesson, not a "bug"
> "What if we need more capacity? With Kubernetes, scaling is one command. Let's go from 2 to 4 copies.
>
> But I'll warn you now: watch closely, because in about 20 seconds **two of them will disappear**. I'll explain why."

⌨️ **TYPE**
```bash
kubectl -n codetocloud scale deploy/codetocloud --replicas=4
kubectl -n codetocloud get pods -o wide
```

👀 **EXPECT**: 4 pods for **~20 seconds**, then back to **2**. The autoscaler (HPA) undoes it.

🗣 **AFTER**
> "There they are, 4 pods… and now watch them go back to 2. Why? Because we have an **autoscaler** watching this app, and it says: *'Traffic is low. 2 copies are enough. Why waste money on 4?'*
>
> Lesson: once an autoscaler manages an app, **it** decides how many copies run, not you. Which is actually what we want, because the autoscaler never sleeps and never forgets. So let's make it work in the other direction."

---

## ⏱ 2:45 — Lab 5: Autoscaling (5 min)

🗣 **BEFORE**
> "Open `k8s/base/hpa.yaml`. HPA means **Horizontal Pod Autoscaler**. 'Horizontal' means *more copies*, not a bigger machine. The rule is simple:
> - keep average CPU around **50%**,
> - never fewer than **2** copies, never more than **5**.
>
> Think of a supermarket. When the queues get long, the manager opens more tills. When it's quiet, they close some. Same idea.
>
> Now let's **attack our own app**. This script starts fake users inside the cluster that hammer the `/load` endpoint, which burns CPU on purpose."

⌨️ **TYPE**
```bash
./scripts/load-test.sh start
kubectl -n codetocloud get hpa,pods -w
```

🗣 **WHILE**: this is your **longest wait (~50 s)**, so keep talking
> "Watch the TARGETS column. It shows CPU usage compared to our 50% target. It updates every 15 seconds or so…
>
> Here's what's happening behind the scenes: **metrics-server** collects CPU numbers from every pod. The **HPA** reads those numbers and does simple maths: *'We're at 200% but I want 50%, so I need about 4 times more pods.'* Then it tells the Deployment to scale up.
>
> Question for you while we wait: who's tried to check results on the university portal on results day? 😅 What happens? *(Let them answer: 'it crashes!')* Exactly. That's a system that can't scale. With an autoscaler, the portal grows when everyone logs in, and shrinks when everyone goes to sleep."

👀 **EXPECT**: TARGETS climbs to `cpu: 150–200%/50%`, REPLICAS climbs **→ 5**, new pods `ContainerCreating` → `Running`. ~50 s.

🗣 **AFTER**
> "**There it goes: 2 → 5 pods**, on its own. Nobody touched anything. And look, the new pods are spread across both nodes again.
>
> Now let's stop the attack."

⌨️ **TYPE**: `Ctrl + C`, then
```bash
./scripts/load-test.sh stop
```

🗣 **AFTER**
> "In a minute or so it'll quietly go back to 2. On AWS, that's real money saved: you **pay for what you use**, not for what you might need on your busiest day."

🆘 **IF the HPA shows `<unknown>` for more than 90 s**: *"metrics-server is still warming up."* Move on to Lab 6 and check `kubectl -n codetocloud get hpa` later.

---

## ⏱ 2:50 — Lab 6: Ship v2 with zero downtime (4 min)

🗣 **BEFORE**
> "Every app needs updates: new features, bug fixes. The old way was: *'The site will be down from midnight to 2 AM for maintenance.'* Today, nobody accepts that. Can you imagine M-Pesa going down for two hours every time Safaricom updates it? 😄
>
> So let's ship **version 2**, and our v2 is **green** instead of orange, so you can see it. **Keep your eyes on the browser.** You'll watch the colour change, and you should never see an error."

⌨️ **TYPE**
```bash
./scripts/local-release.sh v2 "#2ea44f"
```

🗣 **WHILE** (~30 s): point at the map as pods change colour
> "Look: **'🚀 Rolling out v2…'** and a **green v2 pod** just appeared on the map, *next to* the orange ones. For a few seconds **both versions are live at the same time**. Now an orange one greys out… another green one appears…
>
> This is a **rolling update**. Kubernetes doesn't switch everything off and on. It does it **one pod at a time**:
> 1. start one new v2 pod,
> 2. wait until its health check says *'I'm ready'*,
> 3. only **then** send it traffic and remove one old pod,
> 4. repeat.
>
> It's like changing the tyres on a car **one wheel at a time while it's still moving**. We set `maxUnavailable: 0`, which means: never go below full capacity during an update."

👀 **EXPECT**: the browser turns **green pod by pod**, version shows `v2`. The terminal ends with `successfully rolled out` and a history table: `1 release v1 (initial)` / `2 release v2`. ~30 s.

🗣 **AFTER**
> "**Green. Version 2 is live.** Did anyone see an error? No. Users wouldn't even know we deployed. And look at the bottom: Kubernetes keeps a **history** of every release."

🗣 **BEFORE: the rollback**
> "Now, plot twist. 😬 We just found out v2 has a bug. Or the boss hates green. In the old days that meant panic, a frantic midnight fix. With Kubernetes…"

⌨️ **TYPE**
```bash
kubectl -n codetocloud rollout undo deploy/codetocloud
```

👀 **EXPECT**: **'⏪ Rolling back to v1…'**, then back to **orange v1** (~25 s), failed requests still 0.

🗣 **AFTER**
> "…**one command**, and we're back to the last good version, again without downtime. Kubernetes still has the old version's recipe, so going back is just another rolling update."

*(Optional flourish)* ⌨️ `kubectl -n codetocloud rollout history deploy/codetocloud` shows `3 release v1 (initial)`.
> "It even recorded the rollback as a new revision. Every change is tracked."

🗣 **YOUR TURN**
> "Your turn: release a **v3** in your own favourite colour. The command is in the LAB-GUIDE, for example `./scripts/local-release.sh v3 "#8250df"`. Purple, red, whatever you like."

🗣 **BRIDGE**
> "So far, everything has run on **your laptop**. And that's not a toy. That's real Kubernetes. Now let's take the **exact same app, with the exact same YAML files**, and put it on AWS, where the whole world can use it."

---

## ⏱ 2:54 — Lab 7: To the cloud ☁️ (12 min) — students watch

🗣 **BEFORE**
> "For this part, just watch my screen, and get your **phones** ready. 📱
>
> On AWS, we use **Amazon EKS**, the *Elastic Kubernetes Service*. It's the same Kubernetes you just used. The difference: AWS runs the 'brain', the control plane, for us, across three data centres, and keeps it patched and backed up. We just bring our app.
>
> And here's the beautiful part: I did **not** rewrite anything for the cloud. Same Dockerfile. Same YAML. The only difference is one small folder, `k8s/overlays/eks`, which says three things: use a **real AWS load balancer** instead of a laptop port, pull the image from **Amazon ECR**, and spread pods across **Availability Zones**."

**Step A: switch to AWS** *(the cluster was created before the session, see "BEFORE the session" at the top)*

⌨️ **TYPE**
```bash
kubectl config use-context eks-codetocloud
kubectl get nodes -o wide
```

👀 **EXPECT**: 2 nodes named `ip-192-168-….ec2.internal`, `Ready`.

🗣 **AFTER**
> "Same `kubectl` command, but now I'm talking to a cluster in **AWS, in North Virginia, USA**. These two nodes are **real EC2 virtual machines**, in **two different Availability Zones**, which are physically separate data centres. If a whole data centre loses power, our app keeps running in the other one.
>
> And notice: these machines sit in **private subnets**, exactly like Kadima described. Nobody on the internet can reach them directly. The only thing that's public is the **load balancer** in front."

**Step B: QR code on screen**

🗣
> "Now scan this QR code. 📱 Keep the page open. **Your phone is now a user of our cloud application.**
>
> Look at the badge at the top: it's now **orange, 'Amazon EKS · AWS Cloud'**. The load balancer box says **'AWS Network LB'**, and the nodes on the map are named `ip-192-168-…`. Those are real AWS servers. Every phone in this room is drawing the same cluster from its own requests: two pods sharing the load from **this whole room**. Your requests travel from your phone, through the internet, to a **Network Load Balancer** in AWS, and then to one of our pods."

**Step C: the AWS console** (tabs pre-opened)

🗣 *(click through quickly, ~1 minute)*
> - **EKS → our cluster → Compute**: "Here's the cluster and the node group. 2 t3.medium machines."
> - **ECR → repository**: "This is **Elastic Container Registry**, our private image warehouse. Every image here is tagged with the **git commit** that produced it, so we always know exactly what code is running. AWS also **scans each image for security vulnerabilities** automatically."
> - **EC2 → Load Balancers**: "And this is the load balancer Kubernetes created for us. I didn't click anything in this console. Kubernetes asked AWS for it, because our YAML said `type: LoadBalancer`."

**Step D: the pipeline (the wow moment) ✨**

🗣 **BEFORE**
> "Now, on my laptop, I deployed by running scripts myself. But in real companies, **humans don't deploy by hand**. It's slow and people make mistakes. Instead we use a **CI/CD pipeline**: Continuous Integration, Continuous Delivery.
>
> Watch: I'm going to change **one line of code**, and then do **nothing except `git push`**. **Keep the page open on your phones** and watch it change by itself."

In VS Code: `app/app.py` line 19 (`APP_MESSAGE`), change the message to `"Hello Strathmore! 👋"`.

⌨️ **TYPE**
```bash
git commit -am "Hello Strathmore"
git push
```

Open GitHub → **Actions** tab → the running workflow.

🗣 **WHILE** (~70 s total, ~20 s per job): point at each job as it turns green
> "GitHub has picked up my push and started our pipeline. Three stages:
>
> **1 · Test**: it runs our unit tests. If any test fails, the pipeline **stops here** and nothing broken ever reaches users. *(green ✓)*
>
> **2 · Build**: it builds the Docker image, starts it, and does a quick smoke test: *'does it even start?'* *(green ✓)*
>
> **3 · Deploy**: and this is the clever part. GitHub needs permission to deploy into my AWS account. But I **never gave GitHub a password or access key**. Instead it uses **OIDC**: GitHub proves *'I am this repo, on the main branch'*, and AWS gives it a temporary credential that expires in an hour, and that can **only** push to this one ECR repository and **only** deploy into this one namespace. Like a visitor's badge instead of a master key: nothing permanent to steal or leak.
>
> It pushes the image to ECR, tagged with the commit ID, and then does the same rolling update you did on your laptop, on EKS."

👀 **EXPECT**: 3 green ticks in ~70 s; ~10 s later the phones show **"Hello Strathmore! 👋"** and the version = the commit SHA.

🗣 **AFTER**
> "Look at your phones! 🎉 **'Hello Strathmore!'** From one line of code to live in the cloud, for everyone in this room, in about a minute, with **zero downtime**, **tested**, **secure**, and **without me touching a server**. And the version on your screen is the **git commit ID**, so if something breaks we know exactly which change caused it.
>
> This is how modern tech teams ship software: small changes, tested automatically, deployed many times a day."

**Step E: YOU are the traffic spike 🔥 (autoscale on AWS)**

🗣 **BEFORE**
> "One last thing. On the laptop, I attacked the app with a script. This time, **you** are the attack. 😈
>
> Scroll down on your phone to the **🔥 Stress test** button. On three, **everyone press it together**. Your phone will hammer our app for 20 seconds. Ready? **Three, two, one… GO!**"

⌨️ **TYPE** (on your laptop, so the room sees the autoscaler react)
```bash
kubectl -n codetocloud get hpa,pods -w
```

> **Backup**, if not enough phones join in after ~20 s, add your own load: `./scripts/load-test.sh start` (in a second terminal tab).

🗣 **WHILE** (~60 s)
> "Same HPA file, same rule: 50% CPU, 2 to 5 pods. But now these are real cloud servers. If 5 pods weren't enough, the next step in production is to add more **EC2 machines** automatically too, using tools like Cluster Autoscaler or Karpenter. That's a topic for another day."

👀 **EXPECT**: TARGETS jumps well above 50%, pods 2 → 5, spread across both nodes. On the phones: **'🟢 New pod joined'** toasts and new boxes popping onto the map. The latency number climbs, then drops as the new pods take load.

🗣 **AFTER**
> "**You just did that.** This room created a traffic spike, and AWS + Kubernetes grew the app from 2 to 5 pods, across two data centres, without anyone touching anything. Look at your map: new pods appeared while you were pressing. And when the 20 seconds are over, it'll quietly shrink back.
>
> That's results-day traffic, handled."

⌨️ **TYPE**: `Ctrl + C` (and `./scripts/load-test.sh stop` if you started the backup load)

🆘 **IF STUCK**
| Problem | Do this (calmly: "and this is exactly why we always have a plan B 😄") |
|---|---|
| Pipeline fails or is slow > 3 min | `./scripts/eks-deploy.sh demo "#2ea44f"`: same steps from my laptop |
| Phones can't load the URL | Show it in your browser; venue Wi-Fi may block it, so use mobile data |
| `kubectl` to EKS errors / times out | `aws eks update-kubeconfig --name codetocloud --region us-east-1 --alias eks-codetocloud` |
| Internet is completely down | Stay local: "here's the pipeline I ran this morning" (screenshots in your slides) |

---

## ⏱ 3:06 — Wrap-up (4 min)

🗣 **RECAP**
> "Let's look back at the journey we just took in 40 minutes:
> 1. We packaged an app into a **container**, so it runs the same everywhere.
> 2. We ran it on **Kubernetes**, and described *what we want*, not *how*.
> 3. We killed a pod and Kubernetes **healed itself**.
> 4. We attacked it and it **scaled itself**.
> 5. We shipped a new version and rolled it back with **zero downtime**.
> 6. And we pushed one line of code, and a **pipeline** tested it, built it and deployed it securely to **Amazon EKS**, live on your phones.
>
> That is the 'From Code to Cloud' journey. Everything Kadima showed you about the AWS foundation is what makes the second half possible."

🗣 **RESPONSIBILITY**
> "One important lesson before we go: **the cloud bills by the hour**. This EKS setup costs about 30 US cents an hour, so about 7 dollars a day if I forget it. After this session I'll delete **everything** with **one script**, and the script checks that nothing is left running. Whenever you experiment in the cloud: **always clean up**, and set up a **billing alert** in your AWS account on day one."

🗣 **NEXT STEPS**
> "This repo is yours. **Fork it, break it, run it in your own AWS account**. The README explains everything. Where to go next: **AWS Skill Builder** and **AWS Educate** are free; the **Kubernetes docs** have great tutorials; and if you get serious about Kubernetes, look at the **CKAD** certification.
>
> Thank you! Kadima and I will now take your questions."

⌨️ **TYPE** (back to local, so nothing surprises you in Q&A)
```bash
kubectl config use-context kind-codetocloud
```

---

## 🧹 AFTER the session: tear everything down

Do this the **same day**. EKS bills ~US$0.30/hour until it's deleted.

### 1 · Stop anything still generating load
```bash
./scripts/load-test.sh stop                          # on whichever cluster kubectl points at
kubectl config use-context eks-codetocloud && ./scripts/load-test.sh stop   # make sure EKS is quiet too
```

### 2 · AWS: delete all cloud resources (~15 min)
```bash
make eks-check      # see everything that's still running (deletes nothing)
make eks-down       # type "codetocloud" to confirm
```
Deletes, in a safe order: the app and its load balancer → EKS cluster, nodes, NAT gateway, VPC → ECR repo + images → GitHub deploy role → the `AWS_ROLE_ARN` GitHub variable → local kubeconfig entry. It ends with **"ALL CLEAN"**, or lists exactly what's left.

👀 **If it lists leftovers:** a NAT gateway or stack still `deleting` just needs time. Run `make eks-check` again in 5 minutes.

### 3 · Local: delete the Kubernetes cluster
```bash
./scripts/local-down.sh             # = kind delete cluster --name codetocloud
```

### 4 · Local: remove Docker leftovers (optional, frees disk space)
```bash
docker ps                                            # anything still running from the workshop?
docker stop <container-id>                           # only if something is listed
docker rmi codetocloud-app:v1 codetocloud-app:v2     # delete the workshop images
docker image prune -f                                # delete dangling build layers
```
⚠️ Don't run `docker system prune -a`: it deletes **all** your images, including Jenkins and your other projects.

### 5 · Check the bill tomorrow
AWS console → **Billing → Bills**. Charges appear with a delay. You should see a few dollars for today and nothing after.

---

## ✂️ Running late? Cut in this order
1. Lab 4 (scale): fold into Lab 5 ("you can also scale by hand, but the autoscaler would undo it")
2. Step E (autoscale on AWS): you already showed it locally
3. Step C (console tour): one sentence instead
4. Lab 3 (break it): say it, don't do it

**Never cut:** Lab 6 (rollout + rollback) and Step D (git push → EKS). Those are the highlights.

## 🧯 Panic buttons
| Situation | Command |
|---|---|
| Local app broken / messy | `./scripts/local-up.sh` (re-applies everything, ~20 s) |
| Total local mess | `./scripts/local-down.sh && ./scripts/local-up.sh` (~2 min, talk meanwhile) |
| Load generators still running | `./scripts/load-test.sh stop` |
| Wrong cluster | `kubectl config current-context` → `use-context kind-codetocloud` or `eks-codetocloud` |
| Forgot the EKS URL | `kubectl -n codetocloud get svc codetocloud` (EXTERNAL-IP column) |
| Your laptop dies | Open the repo in **Codespaces** from any laptop, then run `local-up.sh` |
| Something weird happens on screen | Say: *"Ah, live demos! This is real infrastructure, not a video."* Smile, check the panic buttons, move on. |

## 💬 Likely questions (short answers)
- **Kubernetes vs ECS / App Runner / Lambda?** Kubernetes is portable and has a huge ecosystem. ECS is simpler if you're all-in on AWS, and Lambda when you don't want servers at all. The *container* is the same in each case.
- **Is Kubernetes overkill for a small app?** Often, yes! For one small app, ECS or App Runner is simpler. Kubernetes shines when you have many services and teams.
- **What exactly does EKS manage?** The control plane (API server, etcd database) across 3 AZs, patched and backed up. We manage the worker nodes (via a managed node group) and our apps.
- **Why private subnets + NAT gateway?** Nodes can't be reached from the internet. NAT lets them *go out* (to pull images and updates) without letting anyone *come in*.
- **Why OIDC instead of access keys?** Keys are permanent and can leak (people accidentally push them to GitHub every day). OIDC credentials last 1 hour and only work for this repo and this branch.
- **How would you add HTTPS and a domain name?** AWS Load Balancer Controller + an Application Load Balancer + a free certificate from ACM + Route 53 for DNS.
- **How much did today cost?** About US$0.30/hour for EKS, nodes, NAT and the load balancer, so a few dollars for the whole day, and zero after the cleanup script.
