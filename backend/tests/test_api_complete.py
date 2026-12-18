"""End-to-end REST API tests covering scans, isolation, Gemini validation, PDF reports, and profile."""

from __future__ import annotations

import io
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from app.config import get_settings
from app.db import DataStore
from app.gemini_service import GeminiService
from app.main import app


@pytest.fixture()
def api_client(tmp_path: Path, monkeypatch):
    monkeypatch.setenv("DATA_DIR", str(tmp_path / "local_data"))
    monkeypatch.setenv("GEMINI_API_KEY", "")
    get_settings.cache_clear()

    import app.db as db_mod
    import app.gemini_service as gem_mod

    db_mod._store = DataStore(data_dir=tmp_path / "local_data")
    gem_mod._gemini_service = GeminiService()
    return TestClient(app)


def test_health_and_ready(api_client: TestClient):
    h = api_client.get("/health")
    assert h.status_code == 200
    assert h.json()["status"] == "ok"

    r = api_client.get("/ready")
    assert r.status_code == 200
    assert r.json()["ml_model_loaded"] is True


def test_flow_message_scan_history_analytics_and_pdf(api_client: TestClient):
    headers = {"X-Guest-Id": "user-flow-1"}
    res = api_client.post(
        "/api/v1/scans/message",
        headers=headers,
        json={
            "content": "URGENT: Your SBI account will be blocked in 10 minutes. Pay ₹4,999 immediately to complete KYC. OTP 123456",
            "channel": "whatsapp",
            "language": "en",
        },
    )
    assert res.status_code == 200
    body = res.json()
    assert body["risk_level"] == "HIGH"
    assert body["scan_id"]
    assert "123456" not in body["redacted_input_preview"]
    assert len(body["warning_signs"]) >= 2

    # History isolation: user-flow-2 cannot see user-flow-1's scan
    other_hist = api_client.get("/api/v1/history", headers={"X-Guest-Id": "user-flow-2"})
    assert other_hist.status_code == 200
    assert other_hist.json()["total"] == 0

    other_get = api_client.get(
        f"/api/v1/history/{body['scan_id']}", headers={"X-Guest-Id": "user-flow-2"}
    )
    assert other_get.status_code == 404

    # Analytics reflects actual scan count
    analytics = api_client.get("/api/v1/analytics", headers=headers)
    assert analytics.status_code == 200
    assert analytics.json()["total_scans"] == 1
    assert analytics.json()["high_risk_count"] == 1

    # PDF report download returns valid PDF bytes
    pdf = api_client.get(f"/api/v1/reports/{body['scan_id']}", headers=headers)
    assert pdf.status_code == 200
    assert pdf.headers["content-type"] == "application/pdf"
    assert pdf.content[:4] == b"%PDF"


def test_screenshot_requires_consent_and_validates_image(api_client: TestClient):
    headers = {"X-Guest-Id": "user-shot"}
    img = Image.new("RGB", (120, 120), color=(20, 40, 80))
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    buf.seek(0)

    no_consent = api_client.post(
        "/api/v1/scans/screenshot",
        headers=headers,
        files={"file": ("shot.png", buf.getvalue(), "image/png")},
        data={"consent_confirmed": "false"},
    )
    assert no_consent.status_code == 400

    with_consent = api_client.post(
        "/api/v1/scans/screenshot",
        headers=headers,
        files={"file": ("shot.png", buf.getvalue(), "image/png")},
        data={
            "consent_confirmed": "true",
            "extracted_hint": "Account blocked today, pay ₹2500 KYC fee",
            "language": "en",
        },
    )
    assert with_consent.status_code == 200
    assert with_consent.json()["extracted_details"]["raw_image_stored"] is False


def test_qr_upi_url_compare_assistant_and_account_delete(api_client: TestClient):
    headers = {"X-Guest-Id": "user-multi"}

    qr = api_client.post(
        "/api/v1/scans/qr",
        headers=headers,
        json={"payload": "upi://pay?pa=helpdesk@okhdfc&pn=RefundSupport&am=1500&tn=Refund"},
    )
    assert qr.status_code == 200
    assert qr.json()["extracted_details"]["merchant_verified"] is False

    upi = api_client.post(
        "/api/v1/scans/upi",
        headers=headers,
        json={
            "upi_id": "refunddesk@ybl",
            "payee_name": "Instant Refund",
            "amount": 1999,
            "request_type": "collect",
            "note": "Approve collect to receive refund",
        },
    )
    assert upi.status_code == 200
    assert upi.json()["risk_level"] in {"HIGH", "SUSPICIOUS"}

    url = api_client.post(
        "/api/v1/scans/url",
        headers=headers,
        json={"url": "http://hdfc-kyc.update-account.example.com/verify"},
    )
    assert url.status_code == 200
    assert url.json()["risk_level"] in {"HIGH", "SUSPICIOUS"}

    cmp_resp = api_client.post(
        "/api/v1/scans/compare",
        headers=headers,
        json={
            "original_content": "Your account will be blocked in 10 minutes. Pay ₹4999 for KYC.",
            "modified_content": "Your parcel will arrive tomorrow afternoon.",
        },
    )
    assert cmp_resp.status_code == 200
    assert len(cmp_resp.json()["removed_warning_signs"]) >= 1

    chat = api_client.post(
        "/api/v1/assistant/chat",
        headers=headers,
        json={"message": "What should I do if I already paid?", "language": "en"},
    )
    assert chat.status_code == 200
    assert "1930" in chat.json()["reply"]

    prof = api_client.patch(
        "/api/v1/profile",
        headers=headers,
        json={"preferred_language": "hi", "display_name": "Nikhil"},
    )
    assert prof.status_code == 200
    assert prof.json()["preferred_language"] == "hi"

    deleted = api_client.delete("/api/v1/account", headers=headers)
    assert deleted.status_code == 200
    hist_after = api_client.get("/api/v1/history", headers=headers)
    assert hist_after.json()["total"] == 0
