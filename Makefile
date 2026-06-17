.PHONY: help venv install test run curl health metrics docker-build docker-run docker-run-detached docker-ps docker-clean docker-clean-all-containers docker-prune-all docker-clean-everything docker-rebuild k8s-load k8s-deploy k8s-up k8s-status k8s-delete monitoring-install monitoring-scrape monitoring-grafana-forward monitoring-prometheus-forward

IMAGE_NAME := gists-api
IMAGE_TAG := local
IMAGE := $(IMAGE_NAME):$(IMAGE_TAG)
CONTAINER_NAME := gists-api
PORT := 8080

help:
	@echo "Available targets:"
	@echo "  make venv                    - Create Python virtual environment"
	@echo "  make install                 - Install dependencies into .venv"
	@echo "  make test                    - Run pytest"
	@echo "  make run                     - Run gunicorn locally on port $(PORT)"
	@echo "  make curl                    - Pretty-print octocat gists (requires jq)"
	@echo "  make health                  - Check /health endpoint"
	@echo "  make metrics                 - Show Prometheus metrics"
	@echo "  make docker-build            - Build Docker image"
	@echo "  make docker-run              - Run container interactively (foreground)"
	@echo "  make docker-run-detached     - Run container in background"
	@echo "  make docker-ps               - List all containers"
	@echo "  make docker-clean            - Remove this project's container and image"
	@echo "  make docker-clean-all-containers - Force-remove ALL containers on the host"
	@echo "  make docker-prune-all        - Remove unused images, networks, build cache"
	@echo "  make docker-clean-everything - All containers + system prune (destructive)"
	@echo "  make docker-rebuild          - Clean project container, build, run detached"
	@echo "  make k8s-load                - Build image and load into minikube/kind"
	@echo "  make k8s-deploy              - Apply deployment and service"
	@echo "  make k8s-up                  - Load image, deploy, restart pods"
	@echo "  make k8s-status              - Show pods and service"
	@echo "  make k8s-delete              - Remove k8s resources"
	@echo "  make monitoring-install      - Install Prometheus + Grafana on minikube"
	@echo "  make monitoring-scrape       - Register gists-api ServiceMonitor"
	@echo "  make monitoring-grafana-forward  - Port-forward Grafana to localhost:3000"
	@echo "  make monitoring-prometheus-forward - Port-forward Prometheus to localhost:9090"

venv:
	python -m venv .venv

install:
	pip install -r requirements.txt

test:mak
	pytest -v

run:
	gunicorn --bind 0.0.0.0:$(PORT) app:app

curl:
	curl -s http://localhost:$(PORT)/octocat | jq .

health:
	curl -fsS http://localhost:$(PORT)/health | jq .

metrics:
	curl -s http://localhost:$(PORT)/metrics  | head -25

docker-build:
	docker build -t $(IMAGE) .

docker-run:
	docker run -p $(PORT):$(PORT) $(IMAGE)

docker-run-detached:
	docker run -d --name $(CONTAINER_NAME) -p $(PORT):$(PORT) $(IMAGE)

docker-ps:
	docker ps -a

docker-clean:
	docker rm -f $(CONTAINER_NAME) || true
	docker rmi $(IMAGE) || true

docker-clean-all-containers:
	docker rm -f $$(docker ps -aq) 2>/dev/null || true

docker-prune-all:
	docker system prune -a --force

docker-clean-everything: docker-clean-all-containers docker-prune-all

docker-rebuild: docker-clean docker-build docker-run-detached

k8s-load: docker-build
	@if command -v minikube >/dev/null 2>&1; then \
		minikube image load $(IMAGE); \
	elif command -v kind >/dev/null 2>&1; then \
		kind load docker-image $(IMAGE); \
	else \
		echo "Install minikube or kind to load images into a local cluster."; \
		exit 1; \
	fi

k8s-deploy:
	kubectl apply -f k8s/namespace.yaml
	kubectl apply -f k8s/deployment.yaml -f k8s/service.yaml

k8s-up: k8s-load k8s-deploy
	kubectl rollout restart deployment/gists-api -n gists
	kubectl rollout status deployment/gists-api -n gists --timeout=180s

k8s-status:
	kubectl get pods,svc -n gists -l app=gists-api

k8s-delete:
	kubectl delete -f k8s/deployment.yaml -f k8s/service.yaml -f k8s/namespace.yaml --ignore-not-found

monitoring-install:
	minikube addons enable metrics-server
	helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
	helm repo update
	kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
	helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
		-n monitoring -f k8s/monitoring/values-minikube.yaml --wait --timeout 10m

monitoring-scrape:
	kubectl apply -f k8s/servicemonitor.yaml

monitoring-grafana-forward:
	@echo "Open http://localhost:3000 on Windows (via Cursor port forward). Login: admin / admin"
	kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80

monitoring-prometheus-forward:
	@echo "Open http://localhost:9090 on Windows (via Cursor port forward)"
	kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090
