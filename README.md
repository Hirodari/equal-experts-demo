# GitHub Gists API

A small Flask service that returns a GitHub user's public gists at `GET /<username>`.

The original exercise instructions are preserved in [ASSIGNMENT.md](ASSIGNMENT.md).

## Prerequisites

- Python 3.12+ **or** Docker
- Optional: `jq` for pretty-printing JSON (`make curl`)

## Quick start (Makefile)

```bash
make venv
source .venv/bin/activate
make install
make test
make run
```

In another terminal:

```bash
make curl
```

See all commands: `make help`

## Manual setup

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
pytest -v
gunicorn --bind 0.0.0.0:8080 app:app
curl -s http://localhost:8080/octocat | jq .
```

## Docker

```bash
make docker-build
make docker-run-detached
make curl
make docker-clean   # remove container and image before re-run
```

Or interactively:

```bash
docker build -t gists-api .
docker run -p 8080:8080 gists-api
```

## API

| Endpoint | Description |
|----------|-------------|
| `GET /<username>` | Public gists for `username` (proxies GitHub) |

Example: `curl http://localhost:8080/octocat`

Upstream GitHub endpoint: `GET https://api.github.com/users/{username}/gists`

Docs: [GitHub Gists REST API](https://docs.github.com/en/rest/gists/gists?apiVersion=2026-03-10)

## Configuration

| Variable | Required | Description |
|----------|----------|-------------|
| `GITHUB_TOKEN` | No | Optional token to increase GitHub API rate limits |

## Versions

| Component | How to check latest |
|-----------|---------------------|
| Python packages | `pip index versions flask` (or PyPI: https://pypi.org/project/Flask/) |
| GitHub API version | https://docs.github.com/en/rest/about-the-rest-api/api-versions |
| Python | `python --version` |
| Docker | `docker --version` |

This project pins GitHub API version `2026-03-10` in `github_api_client.py`.
