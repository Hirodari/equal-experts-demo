"""Shared pytest fixtures for the test suite."""

import pytest

from app import app


@pytest.fixture
def client():
    """
    Flask test client — simulates HTTP requests without starting a real server.

    test_client() is a method on the Flask application object.
    Docs: https://flask.palletsprojects.com/en/latest/testing/
    """
    return app.test_client()
