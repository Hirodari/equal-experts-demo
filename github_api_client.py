import os
import requests

GITHUB_API_BASE = "https://api.github.com"
GITHUB_API_VERSION = "2026-03-10"


def _headers() -> dict[str, str]:
    headers = {
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": GITHUB_API_VERSION,
    }
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    return headers


def fetch_user_gists(username: str) -> tuple[list | None, int]:
    url = f"{GITHUB_API_BASE}/users/{username}/gists"
    try:
        response = requests.get(url, headers=_headers(), timeout=10)
    except requests.RequestException:
        return None, 502

    if response.status_code == 200:
        return response.json(), 200
    if response.status_code == 404:
        return None, 404
    return None, 502
