# Setup and Run

A Flask API that returns a user's public GitHub Gists at `GET /<username>`.

## Prerequisites

- Python 3.12+
- Docker
- minikube + kubectl (for Kubernetes testing)
- Optional: `jq` for pretty JSON

## Three ways to run the app

You do **not** always need Docker. The same Python code can run three different ways:

| Mode | Command | Listens on | Needs image? |
|------|---------|------------|--------------|
| **Tests** | `make test` | Nothing (no server) | No |
| **Local process** | `make run` | `localhost:8080` | No |
| **Docker container** | `make docker-rebuild` | `localhost:8080` | Yes |
| **Kubernetes pod** | `make k8s-up` | `$(minikube ip):30080` | Yes (loaded into minikube) |

```
make test     → pytest mocks GitHub, no HTTP server started
make run      → gunicorn runs app.py directly on your laptop (.venv Python)
make docker-* → app runs inside a container on host Docker
make k8s-up   → app runs as a pod inside minikube
```

**Important:** `make health`, `make curl`, and `make metrics` hit `localhost:8080`. They only work when **gunicorn** or a **host Docker container** is listening on that port — not when the app runs only inside minikube (that uses port 30080 on the minikube IP).

---

## Makefile targets explained

| Target | What it does |
|--------|--------------|
| `make test` | Runs pytest. Mocks GitHub — **no server, no Docker, no network** needed. |
| `make run` | Starts gunicorn as a **plain OS process** using your `.venv`. No container. |
| `make curl` | HTTP GET `localhost:8080/octocat` — needs something running on 8080. |
| `make health` | HTTP GET `localhost:8080/health` — fails with "connection refused" if nothing on 8080. |
| `make metrics` | HTTP GET `localhost:8080/metrics` — Prometheus text format. |

### Why `make test` always works

Tests use Flask's test client and mock `fetch_user_gists`. No real server starts, no port 8080, no GitHub calls.

### Why `make run` works without Docker

```bash
gunicorn --bind 0.0.0.0:8080 app:app
```

This runs Python **directly on your machine**:

```
Your laptop
├── Python (.venv) + gunicorn  ← make run
│     └── loads app.py from disk
└── Docker (optional, separate)
      └── gists-api container  ← make docker-rebuild
```

Docker is optional for local dev. `make run` is the simplest path: install deps, run gunicorn, curl the API.

### Why `make curl` returned 502 (not connection refused)

```json
{"error": "Failed to fetch gists from GitHub"}
```

That JSON comes from `app.py` line 83 — the **app was running and responding**. HTTP 502 means:

- Something **was** listening on `localhost:8080` (gunicorn in another terminal, or a Docker container)
- The app called GitHub and got a failure (rate limit, timeout, network)

So the app was alive; the **upstream GitHub call** failed. Fix: retry later, or set `GITHUB_TOKEN` to increase rate limits.

### Why `make health` failed then worked

| Result | Meaning |
|--------|---------|
| `Couldn't connect to server` | **Nothing** listening on port 8080 (gunicorn stopped, container removed) |
| `{"status":"ok"}` | gunicorn or Docker container **is** running on 8080 |

---

## Clean build from scratch — local (host)

Run from the project root. Use **two terminals** for steps that need a running server.

### Terminal 1 — setup and tests

```bash
cd ~/Documents/scripts/expert/equal-experts-flexible-observant-

# Clean Python env (optional fresh start)
rm -rf .venv
make venv
source .venv/bin/activate
make install

# Tests — no server needed
make test
# expect: 5 passed
```

### Terminal 1 — run app as a process (no Docker)

```bash
source .venv/bin/activate
make run
# leave running; JSON logs appear here on each request
```

### Terminal 2 — smoke test local process

```bash
make health          # {"status":"ok"}
make metrics         # Prometheus text (first lines)
make curl            # octocat gists JSON (or 502 if GitHub rate-limited)

# Optional: reduce GitHub rate limits
export GITHUB_TOKEN=ghp_your_token
# restart make run in terminal 1, then make curl again
```

Stop server in terminal 1: `Ctrl+C`

---

## Clean build from scratch — Docker (host)

```bash
# Ensure nothing else uses port 8080
make docker-clean

# Build image gists-api:local, run container
make docker-rebuild

# Verify container
make docker-ps
docker exec gists-api id                    # uid=999(app) — non-root
docker inspect --format='{{.State.Health.Status}}' gists-api   # healthy

# Smoke test (localhost:8080 → container)
make health
make metrics
make curl

# Observability
docker logs gists-api                      # JSON log lines
```

Cleanup:

```bash
make docker-clean
```

---

## Clean build from scratch — minikube (Kubernetes)

**Prerequisite:** minikube running and kubectl pointed at it.

```bash
kubectl config use-context minikube
minikube status
```

### Full deploy

```bash
# Build on host → copy image into minikube → deploy → restart pods
make k8s-up

# Wait for Ready
make k8s-status
# expect: 1/1 Running in gists namespace
```

### Smoke test (minikube — NOT localhost:8080)

```bash
curl http://$(minikube ip):30080/health
curl http://$(minikube ip):30080/octocat | jq .
curl http://$(minikube ip):30080/metrics | head -5

# Pod logs (same JSON as docker logs)
kubectl logs -n gists -l app=gists-api

# Probes and annotations
kubectl describe pod -n gists -l app=gists-api | grep -A5 "Liveness\|Readiness"
kubectl get pod -n gists -l app=gists-api -o yaml | grep prometheus.io
```

Alternative URL helper:

```bash
minikube service gists-api --url
```

Cleanup:

```bash
make k8s-delete
# Destroy entire cluster (optional):
# minikube delete
```

---

## Image build and minikube

- **`docker build` runs on host Docker** — the Dockerfile is on your laptop, not inside minikube.
- **`minikube image load gists-api:local`** copies the built image into minikube's internal Docker so pods can use it.
- Image tag in Makefile/deployment must match: `gists-api:local`

Production would push to a registry (GCR, ECR) and reference the full path in `deployment.yaml`. Local minikube skips the registry and loads directly.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `connection refused` on `make health` | Nothing on port 8080 | Run `make run` or `make docker-rebuild` |
| `502` on `make curl` | App running, GitHub failed | Retry; set `GITHUB_TOKEN` |
| `ImagePullBackOff` in K8s | Image not in minikube | `make k8s-up` (build + load + restart) |
| Port 8080 in use | Old container or gunicorn | `make docker-clean`; kill gunicorn |
| `make health` works but you deleted Docker | gunicorn still running in a terminal | `make run` or check `lsof -i :8080` |

Check what owns port 8080:

```bash
ss -tlnp | grep 8080
# or: lsof -i :8080
```

---

## Quick reference

```bash
# Local process
make test && make run          # terminal 1
make health && make curl       # terminal 2

# Docker
make docker-rebuild && make health

# Kubernetes
make k8s-up && make k8s-status
curl http://$(minikube ip):30080/health
```

See `make help` for all targets.

---

## Monitoring — Prometheus + Grafana (minikube)

Simple stack for node CPU/memory/disk and pod metrics. Alertmanager is disabled to keep it lightweight.

### Install (once)

```bash
make k8s-up                  # app must be running first
make monitoring-install      # ~5–10 min; installs Prometheus + Grafana
make monitoring-scrape       # tell Prometheus to scrape gists-api /metrics
```

Verify:

```bash
kubectl get pods -n monitoring
kubectl top nodes            # needs metrics-server
kubectl top pods -n default
```

### View dashboards from Windows (Cursor SSH)

**Step 1** — on Linux (Cursor terminal), start port-forward:

```bash
make monitoring-grafana-forward
# keeps running; leave this terminal open
```

**Step 2** — in Cursor on Windows:

1. Open the **Ports** panel (View → Ports, or bottom panel "Ports" tab)
2. Cursor should auto-detect port `3000` from the forward — if not, click **Forward a Port** → enter `3000`
3. Open `http://localhost:3000` in your **Windows** browser

Login: `admin` / `admin`

**Prometheus UI (optional):**

```bash
make monitoring-prometheus-forward
# browser: http://localhost:9090
```

### Useful Grafana dashboards (built-in)

After login → Dashboards → Browse:

| Dashboard | Shows |
|-----------|-------|
| **Kubernetes / Compute Resources / Node** | Node CPU, memory |
| **Kubernetes / Compute Resources / Pod** | Pod CPU, memory |
| **Node Exporter / Nodes** | Disk, CPU, memory per node |

### Query your app metrics in Prometheus

Open Prometheus (`localhost:9090`) → Graph:

```
http_requests_total
github_api_requests_total
http_request_duration_seconds_count
```

### Optional: enable alerting later

Edit `k8s/monitoring/values-minikube.yaml`, set `alertmanager.enabled: true`, then `make monitoring-install`.

### Teardown monitoring

```bash
helm uninstall monitoring -n monitoring
kubectl delete namespace monitoring
```
