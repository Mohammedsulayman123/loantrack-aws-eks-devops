from contextlib import asynccontextmanager
from unittest.mock import AsyncMock, MagicMock

import pytest
from fastapi.testclient import TestClient

import main


@pytest.fixture
def client(monkeypatch):
    """Provide a TestClient without launching a real PostgreSQL connection loop."""
    monkeypatch.setattr(main, "db_pool", None)
    monkeypatch.setattr(main, "is_connecting", False)

    @asynccontextmanager
    async def noop_lifespan(app):
        yield

    monkeypatch.setattr(main.app.router, "lifespan_context", noop_lifespan)
    with TestClient(main.app) as test_client:
        yield test_client


def _mock_pool(fetchval_return=1, fetch_return=None, fetchrow_return=None):
    conn = AsyncMock()
    conn.fetchval = AsyncMock(return_value=fetchval_return)
    conn.fetch = AsyncMock(return_value=fetch_return or [])
    conn.fetchrow = AsyncMock(return_value=fetchrow_return)

    acquire_cm = MagicMock()
    acquire_cm.__aenter__ = AsyncMock(return_value=conn)
    acquire_cm.__aexit__ = AsyncMock(return_value=False)

    pool = MagicMock()
    pool.acquire = MagicMock(return_value=acquire_cm)
    return pool, conn


def test_healthz_returns_200(client):
    response = client.get("/healthz")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "healthy"
    assert body["service"] == "loantrack-backend"


def test_readyz_returns_503_when_pool_uninitialized(client):
    response = client.get("/readyz")
    assert response.status_code == 503
    assert response.json()["status"] == "not_ready"


def test_readyz_returns_200_when_db_connected(client, monkeypatch):
    pool, _ = _mock_pool(fetchval_return=1)
    monkeypatch.setattr(main, "db_pool", pool)

    response = client.get("/readyz")
    assert response.status_code == 200
    assert response.json()["status"] == "ready"
    assert response.json()["database"] == "connected"


def test_get_loans_returns_records(client, monkeypatch):
    sample_rows = [
        {
            "id": 1,
            "borrower_name": "Alice Henderson",
            "loan_amount": 350000.0,
            "property_city": "Austin",
            "status": "APPROVED",
            "created_at": "2026-01-01T00:00:00Z",
        }
    ]
    pool, _ = _mock_pool(fetch_return=sample_rows)
    monkeypatch.setattr(main, "db_pool", pool)

    response = client.get("/loans")
    assert response.status_code == 200
    body = response.json()
    assert body["count"] == 1
    assert body["loans"][0]["borrower_name"] == "Alice Henderson"


def test_create_loan_validates_payload(client, monkeypatch):
    pool, _ = _mock_pool()
    monkeypatch.setattr(main, "db_pool", pool)

    response = client.post(
        "/loans",
        json={"borrower_name": "A", "loan_amount": -100, "property_city": "NY"},
    )
    assert response.status_code == 422


def test_create_loan_returns_201(client, monkeypatch):
    created_row = {
        "id": 7,
        "borrower_name": "Sarah Jenkins",
        "loan_amount": 250000.0,
        "property_city": "Austin",
        "status": "PENDING",
        "created_at": "2026-01-02T00:00:00Z",
    }
    pool, _ = _mock_pool(fetchrow_return=created_row)
    monkeypatch.setattr(main, "db_pool", pool)

    response = client.post(
        "/loans",
        json={
            "borrower_name": "Sarah Jenkins",
            "loan_amount": 250000.0,
            "property_city": "Austin",
            "status": "PENDING",
        },
    )
    assert response.status_code == 201
    assert response.json()["loan"]["id"] == 7
