import pytest

import app as webapp


@pytest.fixture
def client():
    webapp.app.config["TESTING"] = True
    with webapp.app.test_client() as c:
        yield c


def test_home_page_renders(client):
    r = client.get("/")
    assert r.status_code == 200
    assert b"From Code to Cloud" in r.data


def test_info_reports_pod_and_version(client):
    d = client.get("/api/info").get_json()
    assert {"version", "pod", "node", "color", "requests_served_by_this_pod"} <= d.keys()


def test_request_counter_increases(client):
    first = client.get("/api/info").get_json()["requests_served_by_this_pod"]
    second = client.get("/api/info").get_json()["requests_served_by_this_pod"]
    assert second == first + 1


@pytest.mark.parametrize("path", ["/healthz", "/readyz"])
def test_probes(client, path):
    assert client.get(path).status_code == 200


def test_load_is_capped(client):
    d = client.get("/load?ms=999999").get_json()
    assert d["burned_ms"] == 2000
