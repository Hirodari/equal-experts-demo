.PHONY: help venv install test run curl docker-build docker-run docker-run-detached docker-ps docker-clean docker-clean-all-containers docker-prune-all docker-clean-everything docker-rebuild

IMAGE_NAME := gists-api
CONTAINER_NAME := gists-api
PORT := 8080

help:
	@echo "Available targets:"
	@echo "  make venv                    - Create Python virtual environment"
	@echo "  make install                 - Install dependencies into .venv"
	@echo "  make test                    - Run pytest"
	@echo "  make run                     - Run gunicorn locally on port $(PORT)"
	@echo "  make curl                    - Pretty-print octocat gists (requires jq)"
	@echo "  make docker-build            - Build Docker image"
	@echo "  make docker-run              - Run container interactively (foreground)"
	@echo "  make docker-run-detached     - Run container in background"
	@echo "  make docker-ps               - List all containers"
	@echo "  make docker-clean            - Remove this project's container and image"
	@echo "  make docker-clean-all-containers - Force-remove ALL containers on the host"
	@echo "  make docker-prune-all        - Remove unused images, networks, build cache"
	@echo "  make docker-clean-everything - All containers + system prune (destructive)"
	@echo "  make docker-rebuild          - Clean project container, build, run detached"

venv:
	python -m venv .venv

install:
	pip install -r requirements.txt

test:
	pytest -v

run:
	gunicorn --bind 0.0.0.0:$(PORT) app:app

curl:
	curl -s http://localhost:$(PORT)/octocat | jq .

docker-build:
	docker build -t $(IMAGE_NAME) .

docker-run:
	docker run -p $(PORT):$(PORT) $(IMAGE_NAME)

docker-run-detached:
	docker run -d --name $(CONTAINER_NAME) -p $(PORT):$(PORT) $(IMAGE_NAME)

docker-ps:
	docker ps -a

docker-clean:
	docker rm -f $(CONTAINER_NAME) || true
	docker rmi $(IMAGE_NAME) || true

docker-clean-all-containers:
	docker rm -f $$(docker ps -aq) 2>/dev/null || true

docker-prune-all:
	docker system prune -a --force

docker-clean-everything: docker-clean-all-containers docker-prune-all

docker-rebuild: docker-clean docker-build docker-run-detached
