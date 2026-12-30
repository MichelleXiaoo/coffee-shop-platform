"""
Tests for the Flask app, exercising the in-memory storage path only.
Run with ORDERS_TABLE unset (the default in this sandbox) so save_order()/
list_orders() use the _memory_orders list instead of DynamoDB. This avoids
needing any AWS mocking library.
"""

import os
import sys
import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

os.environ.pop("ORDERS_TABLE", None)

import app as app_module  # noqa: E402

@pytest.fixture
def client():
    app_module._memory_orders.clear()
    app_module.app.config.update(TESTING=True)
    with app_module.app.test_client() as test_client:
        yield test_client
    app_module._memory_orders.clear()

def test_index_returns_200_and_lists_menu(client):
    resp = client.get("/")
    assert resp.status_code == 200

    body = resp.get_data(as_text=True)
    for item in app_module.MENU:
        assert item["name"] in body

def test_health_reports_ok_and_memory_storage(client):
    resp = client.get("/health")
    assert resp.status_code == 200

    data = resp.get_json()
    assert data["status"] == "ok"
    assert data["storage"] == "memory"

def test_order_with_valid_data_creates_order_and_redirects(client):
    resp = client.post("/order", data={"item": "Latte", "customer": "Alex"})

    assert resp.status_code == 302
    assert len(app_module._memory_orders) == 1
    assert app_module._memory_orders[0]["item"] == "Latte"
    assert app_module._memory_orders[0]["customer"] == "Alex"

    index = client.get("/")
    assert "Latte" in index.get_data(as_text=True)

def test_order_missing_customer_does_not_create_order(client):
    before = len(app_module._memory_orders)

    resp = client.post("/order", data={"item": "Latte"})

    assert resp.status_code == 302
    assert len(app_module._memory_orders) == before

def test_order_missing_item_does_not_create_order(client):
    before = len(app_module._memory_orders)

    resp = client.post("/order", data={"customer": "Alex"})

    assert resp.status_code == 302
    assert len(app_module._memory_orders) == before
