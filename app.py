import logging
import os
import time

from flask import Flask, Response, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from github_api_client import fetch_user_gists
from logging_config import configure_logging

configure_logging(os.environ.get("LOG_LEVEL", "INFO"))
logger = logging.getLogger("gists-api")

app = Flask(__name__)

# Metrics: how many requests, how long they take, how GitHub responds.
HTTP_REQUESTS = Counter(
    "http_requests_total",
    "Total HTTP requests",
    ["method", "endpoint", "status"],
)
HTTP_DURATION = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency in seconds",
    ["method", "endpoint"],
)
GITHUB_CALLS = Counter(
    "github_api_requests_total",
    "GitHub API requests made by the service",
    ["status"],
)

# Probes and Prometheus scrapes should not pollute app logs/metrics.
SKIP_OBSERVABILITY = {"/health", "/metrics"}


@app.before_request
def start_timer():
    g.start_time = time.perf_counter()


@app.after_request
def log_and_measure(response):
    if request.path in SKIP_OBSERVABILITY:
        return response

    duration_s = time.perf_counter() - g.start_time
    endpoint = request.endpoint or "unknown"

    logger.info(
        "request completed",
        extra={
            "method": request.method,
            "path": request.path,
            "status": response.status_code,
            "duration_ms": round(duration_s * 1000, 2),
        },
    )
    HTTP_REQUESTS.labels(request.method, endpoint, str(response.status_code)).inc()
    HTTP_DURATION.labels(request.method, endpoint).observe(duration_s)
    return response


@app.route("/health")
def health():
    return jsonify({"status": "ok"}), 200


@app.route("/metrics")
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)


@app.route("/<username>")
def get_user_gists(username: str):
    gists, status = fetch_user_gists(username)
    GITHUB_CALLS.labels(str(status)).inc()

    if status == 200:
        return jsonify(gists)
    if status == 404:
        return jsonify({"error": "User not found"}), 404
    return jsonify({"error": "Failed to fetch gists from GitHub"}), 502
