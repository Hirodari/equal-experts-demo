from flask import Flask, jsonify

from github_api_client import fetch_user_gists

app = Flask(__name__)


@app.route("/<username>")
def get_user_gists(username: str):
    gists, status = fetch_user_gists(username)

    if status == 200:
        return jsonify(gists)
    if status == 404:
        return jsonify({"error": "User not found"}), 404
    return jsonify({"error": "Failed to fetch gists from GitHub"}), 502
