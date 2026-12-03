import os
import sys

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from app import app  # noqa: E402


def client():
    app.config["TESTING"] = True
    return app.test_client()


def test_health_returns_ok():
    response = client().get("/health")
    assert response.status_code == 200
    assert response.get_json()["status"] == "ok"


def test_index_shows_version():
    response = client().get("/")
    assert response.status_code == 200
    assert "version" in response.get_json()


def test_db_not_configured_without_secret(monkeypatch):
    monkeypatch.delenv("DB_SECRET_ARN", raising=False)
    response = client().get("/db")
    assert response.get_json()["database"] == "not configured"
