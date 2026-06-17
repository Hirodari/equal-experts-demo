"""API tests for GET /<username> — GitHub calls are mocked (no live network)."""

from unittest.mock import patch

SAMPLE_GIST = {
    "id": "abc123",
    "html_url": "https://gist.github.com/octocat/abc123",
    "description": "Example gist",
    "public": True,
    "created_at": "2020-01-01T00:00:00Z",
    "updated_at": "2020-01-02T00:00:00Z",
}


def test_octocat_returns_gists(client):
    # patch replaces app.fetch_user_gists so we never call GitHub in tests.
    # return_value simulates what fetch_user_gists would return: (data, status).
    # client is injected by pytest from conftest.py (no import needed).
    with patch("app.fetch_user_gists", return_value=([SAMPLE_GIST], 200)):
        response = client.get("/octocat")

    assert response.status_code == 200
    data = response.get_json()
    assert isinstance(data, list)
    assert len(data) == 1
    assert data[0]["id"] == "abc123"
    assert data[0]["html_url"] == "https://gist.github.com/octocat/abc123"


def test_user_not_found(client):
    with patch("app.fetch_user_gists", return_value=(None, 404)):
        response = client.get("/nonexistent-user")

    assert response.status_code == 404
    assert response.get_json() == {"error": "User not found"}


def test_github_error(client):
    with patch("app.fetch_user_gists", return_value=(None, 502)):
        response = client.get("/octocat")

    assert response.status_code == 502
    assert response.get_json() == {"error": "Failed to fetch gists from GitHub"}


def test_health(client):
    response = client.get("/health")

    assert response.status_code == 200
    assert response.get_json() == {"status": "ok"}


def test_metrics(client):
    response = client.get("/metrics")

    assert response.status_code == 200
    assert "http_requests_total" in response.get_data(as_text=True)
