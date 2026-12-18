"""Tests for redaction, QR/UPI parsing, URL phishing checks, and privacy guarantees."""

from __future__ import annotations

from app.scanners import (
    analyze_message_rules,
    inspect_url_heuristics,
    mask_upi_id,
    parse_qr_payload,
    redact_sensitive_text,
)


def test_redact_sensitive_text_masks_otp_pin_card_phone():
    raw = "OTP: 482910 PIN=9876 CVV 749 Card 4111 2222 3333 4444 Call +91 9876543210 or pay john.doe@okicici"
    redacted = redact_sensitive_text(raw)
    assert "482910" not in redacted
    assert "9876" not in redacted
    assert "749" not in redacted
    assert "4111 2222 3333 4444" not in redacted
    assert "9876543210" not in redacted
    assert "john.doe@okicici" not in redacted
    assert "****-****-****-4444" in redacted
    assert "******3210" in redacted


def test_mask_upi_id():
    assert mask_upi_id("rahulverma@okaxis") == "ra******ma@okaxis"
    assert mask_upi_id("ab@ybl") == "**@ybl"


def test_parse_qr_upi_payload():
    upi = "upi://pay?pa=scammer99@ybl&pn=VerifyRefund&am=4999&tn=KYC+Fee"
    parsed = parse_qr_payload(upi)
    assert parsed["payload_type"] == "upi_payment"
    assert parsed["masked_upi_id"] == "sc*****99@ybl"
    assert "scammer99@ybl" not in parsed["raw_preview"]
    assert parsed["requested_amount"] == "4999"
    assert parsed["merchant_verified"] is False


def test_url_heuristics_detect_lookalike_and_shortener():
    phish = inspect_url_heuristics("http://sbi-kyc.verify-login.example.com/kyc")
    reasons = [w.reason for w in phish["warnings"]]
    assert "Unencrypted HTTP link" in reasons
    assert any("brand" in r.lower() or "subdomain" in r.lower() for r in reasons)
    assert phish["external_reputation_checked"] is False

    short = inspect_url_heuristics("https://bit.ly/3xFakeKyc")
    assert short["is_shortener"] is True
    assert any("shortener" in w.reason.lower() for w in short["warnings"])


def test_message_rules_detect_kyc_scam_and_hindi_fallback():
    msg = "Your account will be blocked in 10 minutes. Pay ₹4,999 immediately to complete KYC."
    payload, src = analyze_message_rules(msg, language="hi")
    assert payload.risk_level == "HIGH"
    assert len(payload.warning_signs) >= 2
    assert payload.language == "hi"
    assert payload.hindi_explanation
    assert src == "Local Rule-Based Analysis"
