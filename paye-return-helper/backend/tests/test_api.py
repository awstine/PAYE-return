from fastapi.testclient import TestClient
import pytest

import database
from main import app


@pytest.fixture()
def client(tmp_path, monkeypatch):
    db_file = tmp_path / "test_paye.db"
    monkeypatch.setenv("DATABASE_PATH", str(db_file))
    database.init_db(db_file)
    with TestClient(app) as test_client:
        yield test_client


def test_calculate_endpoint_matches_expected_breakdown(client):
    response = client.post("/calculate", json={"gross_salary": "85000"})

    assert response.status_code == 200
    assert response.json() == {
        "gross_salary": "85000.00",
        "nssf": "4320.00",
        "shif": "2337.50",
        "housing_levy": "1275.00",
        "taxable_pay": "77067.50",
        "tax_before_relief": "17903.60",
        "personal_relief": "2400.00",
        "paye": "15503.60",
    }


def test_calculate_endpoint_rejects_negative_salary(client):
    response = client.post("/calculate", json={"gross_salary": "-500"})

    assert response.status_code == 422
    body = response.json()
    assert body["error"]["code"] == "VALIDATION_ERROR"
    assert "gross_salary" in body["error"]["details"]


def test_create_partial_draft_update_and_submit_flow(client):
    # Step 1 draft without gross salary yet
    create_resp = client.post(
        "/returns",
        json={
            "full_name": "Amina Wanjiku",
            "kra_pin": "A123456789B",
            "month": "2026-12",
        },
    )
    assert create_resp.status_code == 201
    draft = create_resp.json()
    assert draft["status"] == "DRAFT"
    assert draft["gross_salary"] is None
    assert draft["paye"] is None

    # Submitting without gross salary should be rejected
    incomplete_submit = client.post(f"/returns/{draft['id']}/submit")
    assert incomplete_submit.status_code == 422
    assert incomplete_submit.json()["error"]["code"] == "INCOMPLETE_RETURN"

    # Reopen and update draft with gross salary
    update_resp = client.put(
        f"/returns/{draft['id']}",
        json={
            "full_name": "Amina Wanjiku",
            "kra_pin": "A123456789B",
            "month": "2026-12",
            "gross_salary": "30000",
        },
    )
    assert update_resp.status_code == 200
    updated = update_resp.json()
    assert updated["gross_salary"] == "30000.00"
    assert updated["paye"] == "731.25"

    # Submit return
    submit_resp = client.post(f"/returns/{draft['id']}/submit")
    assert submit_resp.status_code == 200
    submitted = submit_resp.json()
    assert submitted["status"] == "SUBMITTED"
    assert submitted["submitted_at"] is not None
    assert submitted["paye"] == "731.25"

    # Submitted return must be immutable: edit, delete, and re-submit all return 409
    edit_submitted = client.put(
        f"/returns/{draft['id']}",
        json={
            "full_name": "Changed Name",
            "kra_pin": "A123456789B",
            "month": "2026-12",
            "gross_salary": "50000",
        },
    )
    assert edit_submitted.status_code == 409
    assert edit_submitted.json()["error"]["code"] == "RETURN_SUBMITTED"

    delete_submitted = client.delete(f"/returns/{draft['id']}")
    assert delete_submitted.status_code == 409
    assert delete_submitted.json()["error"]["code"] == "RETURN_SUBMITTED"

    resubmit = client.post(f"/returns/{draft['id']}/submit")
    assert resubmit.status_code == 409
    assert resubmit.json()["error"]["code"] == "RETURN_ALREADY_SUBMITTED"


def test_list_returns_filter_by_status_and_search_by_name_or_pin(client):
    r1 = client.post(
        "/returns",
        json={
            "full_name": "John Otieno",
            "kra_pin": "A111111111K",
            "month": "2026-11",
            "gross_salary": "85000",
        },
    ).json()
    client.post(f"/returns/{r1['id']}/submit")

    client.post(
        "/returns",
        json={
            "full_name": "Grace Mutua",
            "kra_pin": "P999999999Z",
            "month": "2026-12",
            "gross_salary": "20000",
        },
    )

    submitted_only = client.get("/returns", params={"status": "SUBMITTED"}).json()["items"]
    assert len(submitted_only) == 1
    assert submitted_only[0]["full_name"] == "John Otieno"

    draft_only = client.get("/returns", params={"status": "DRAFT"}).json()["items"]
    assert len(draft_only) == 1
    assert draft_only[0]["full_name"] == "Grace Mutua"

    by_name = client.get("/returns", params={"search": "grace"}).json()["items"]
    assert len(by_name) == 1
    assert by_name[0]["kra_pin"] == "P999999999Z"

    by_pin = client.get("/returns", params={"search": "A111111111K"}).json()["items"]
    assert len(by_pin) == 1
    assert by_pin[0]["full_name"] == "John Otieno"


def test_validation_rejects_invalid_kra_pin_and_month(client):
    response = client.post(
        "/returns",
        json={
            "full_name": "Test User",
            "kra_pin": "B123456789C",
            "month": "2026-13",
            "gross_salary": "50000",
        },
    )

    assert response.status_code == 422
    details = response.json()["error"]["details"]
    assert "kra_pin" in details
    assert "month" in details


def test_delete_draft_succeeds_and_missing_return_returns_404(client):
    draft = client.post(
        "/returns",
        json={
            "full_name": "David Kiprop",
            "kra_pin": "P000123456M",
            "month": "2026-12",
        },
    ).json()

    delete_resp = client.delete(f"/returns/{draft['id']}")
    assert delete_resp.status_code == 200
    assert delete_resp.json() == {"deleted": True, "id": draft["id"]}

    missing_resp = client.get(f"/returns/{draft['id']}")
    assert missing_resp.status_code == 404
    assert missing_resp.json()["error"]["code"] == "NOT_FOUND"


def test_consistent_error_shape_for_bad_query_and_missing_body_fields(client):
    bad_filter = client.get("/returns", params={"status": "INVALID"})
    assert bad_filter.status_code == 400
    assert bad_filter.json()["error"]["code"] == "INVALID_FILTER"

    missing_salary = client.post("/calculate", json={})
    assert missing_salary.status_code == 422
    assert missing_salary.json()["error"]["code"] == "VALIDATION_ERROR"
    assert "gross_salary" in missing_salary.json()["error"]["details"]


def test_calculate_accepts_numeric_json_input(client):
    response = client.post("/calculate", json={"gross_salary": 1000000})
    assert response.status_code == 200
    assert response.json()["paye"] == "293496.35"
