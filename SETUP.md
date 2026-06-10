# Setup and Run

A Flask API that returns a user's public GitHub Gists at `GET /<username>`.

## Prerequisites

- Python 3.12+ **or** Docker

## Local setup

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

## Run locally

```bash
gunicorn --bind 0.0.0.0:8080 app:app
```

Example:

```bash
curl http://localhost:8080/octocat
```

## Run tests

```bash
pytest -v
```

## Docker

Build and run:

```bash
docker build -t gists-api .
docker run -p 8080:8080 gists-api
```

Example:

```bash
curl http://localhost:8080/octocat
```

## Notes

- No GitHub token is required for public gists.
- Optionally set `GITHUB_TOKEN` to reduce GitHub API rate limiting during manual testing.
