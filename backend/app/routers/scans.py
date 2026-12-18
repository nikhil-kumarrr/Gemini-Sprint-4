"""Scanning endpoints: message, screenshot, QR, UPI, URL, and What-Changed comparison."""

from __future__ import annotations

import io
from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, File, Form, HTTPException, UploadFile, status
from PIL import Image, UnidentifiedImageError

from app.auth import CurrentUser
from app.config import get_settings
from app.db import get_store
from app.gemini_service import get_gemini_service
from app.scanners import (
    inspect_url_heuristics,
    mask_upi_id,
    parse_qr_payload,
    redact_sensitive_text,
)
from app.schemas import (
    CompareScansRequest,
    CompareScansResponse,
    GeminiScanPayload,
    LanguageCode,
    MessageScanRequest,
    QRScanRequest,
    ScanResult,
    UPIScanRequest,
    URLScanRequest,
    WarningSign,
)

router = APIRouter(prefix="/api/v1/scans", tags=["scans"])

ALLOWED_IMAGE_MIME = {"image/png", "image/jpeg", "image/jpg", "image/webp"}


def _persist_if_allowed(user, result: ScanResult, save_to_history: bool) -> ScanResult:
    if not save_to_history:
        return result
    store = get_store()
    profile = store.get_profile(user)
    if not profile.get("save_scan_history", True):
        return result
    saved = store.save_scan(user, result.model_dump(mode="json"))
    result.scan_id = saved["scan_id"]
    raw_dt = saved["created_at"]
    result.created_at = datetime.fromisoformat(raw_dt) if isinstance(raw_dt, str) else raw_dt
    return result


def _to_scan_result(
    payload: GeminiScanPayload,
    scan_type: str,
    source: str,
    redacted_preview: str,
    extracted_details: dict | None = None,
) -> ScanResult:
    return ScanResult(
        scan_type=scan_type,  # type: ignore[arg-type]
        risk_level=payload.risk_level,
        category=payload.category,
        summary=payload.summary,
        analysis_source=source,
        warning_signs=payload.warning_signs,
        recommended_actions=payload.recommended_actions,
        verification_checklist=payload.verification_checklist,
        uncertainties=payload.uncertainties,
        language=payload.language,
        explanation=payload.explanation or payload.summary,
        hindi_explanation=payload.hindi_explanation,
        redacted_input_preview=redacted_preview,
        extracted_details=extracted_details or {},
    )


@router.post("/message", response_model=ScanResult)
def scan_message(body: MessageScanRequest, user: CurrentUser) -> ScanResult:
    gemini = get_gemini_service()
    safe_preview = redact_sensitive_text(body.content)
    payload, source = gemini.analyze_text(
        content=body.content,
        scan_type=f"{body.channel} financial message",
        language=body.language,
        extra_context={"channel": body.channel},
        demo_mode=body.demo_mode,
    )
    res = _to_scan_result(
        payload,
        scan_type="message",
        source=source,
        redacted_preview=safe_preview[:500],
        extracted_details={"channel": body.channel},
    )
    return _persist_if_allowed(user, res, body.save_to_history)


@router.post("/screenshot", response_model=ScanResult)
async def scan_screenshot(
    user: CurrentUser,
    file: Annotated[UploadFile, File(...)],
    consent_confirmed: Annotated[bool, Form()] = False,
    extracted_hint: Annotated[str, Form()] = "",
    language: Annotated[LanguageCode, Form()] = "en",
    save_to_history: Annotated[bool, Form()] = True,
    demo_mode: Annotated[bool, Form()] = False,
) -> ScanResult:
    if not consent_confirmed:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Explicit user consent is required before uploading a redacted screenshot for cloud processing.",
        )

    content_type = (file.content_type or "").lower()
    if content_type not in ALLOWED_IMAGE_MIME:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail="Unsupported image format. Upload PNG, JPEG, or WEBP.",
        )

    settings = get_settings()
    raw_bytes = await file.read()
    if not raw_bytes or len(raw_bytes) > settings.max_upload_bytes:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"Image upload must be between 1 byte and {settings.max_upload_mb} MB.",
        )

    try:
        img = Image.open(io.BytesIO(raw_bytes))
        img.verify()
        # Re-open and strip EXIF/metadata cleanly before sending to Gemini; never persist raw image bytes.
        clean_img = Image.open(io.BytesIO(raw_bytes)).convert("RGB")
        buf = io.BytesIO()
        clean_img.save(buf, format="JPEG", quality=88)
        clean_bytes = buf.getvalue()
        width, height = clean_img.size
    except (UnidentifiedImageError, OSError) as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail=f"Invalid image file: {exc}"
        ) from exc

    gemini = get_gemini_service()
    payload, source = gemini.analyze_screenshot(
        image_bytes=clean_bytes,
        mime_type="image/jpeg",
        extracted_hint=extracted_hint,
        language=language,
        demo_mode=demo_mode,
    )
    safe_hint = redact_sensitive_text(extracted_hint) or f"Screenshot ({width}x{height}px, metadata stripped, not stored)"
    res = _to_scan_result(
        payload,
        scan_type="screenshot",
        source=source,
        redacted_preview=safe_hint[:500],
        extracted_details={
            "image_width": width,
            "image_height": height,
            "metadata_stripped": True,
            "raw_image_stored": False,
        },
    )
    return _persist_if_allowed(user, res, save_to_history)


@router.post("/qr", response_model=ScanResult)
def scan_qr(body: QRScanRequest, user: CurrentUser) -> ScanResult:
    parsed = parse_qr_payload(body.payload)
    gemini = get_gemini_service()
    payload, source = gemini.analyze_text(
        content=body.payload,
        scan_type="QR code payload",
        language=body.language,
        extra_context=parsed,
        demo_mode=body.demo_mode,
    )

    if parsed["payload_type"] in ("upi_payment", "upi_mandate"):
        payload.warning_signs.append(
            WarningSign(
                evidence=parsed.get("masked_upi_id") or "UPI QR payload",
                reason="QR merchant identity cannot be cryptographically verified from static payload alone",
                explanation="Always confirm the recipient name and UPI ID inside your official UPI app before entering a PIN. Remember: receiving money never requires scanning a QR or entering a PIN.",
                severity="medium",
            )
        )
        if payload.risk_level == "LOW":
            payload.risk_level = "SUSPICIOUS"
    elif parsed["payload_type"] == "url":
        url_warnings = parsed.get("url_analysis", {}).get("warnings", [])
        if url_warnings:
            for w in url_warnings:
                payload.warning_signs.append(WarningSign(**w) if isinstance(w, dict) else w)
            if payload.risk_level == "LOW":
                payload.risk_level = "SUSPICIOUS"

    payload.uncertainties.append(
        "QR analysis inspects the decoded string only and never executes payment URIs or fetches linked pages."
    )
    res = _to_scan_result(
        payload,
        scan_type="qr",
        source=source,
        redacted_preview=str(parsed.get("raw_preview", ""))[:500],
        extracted_details=parsed,
    )
    return _persist_if_allowed(user, res, body.save_to_history)


@router.post("/upi", response_model=ScanResult)
def scan_upi(body: UPIScanRequest, user: CurrentUser) -> ScanResult:
    masked_upi = mask_upi_id(body.upi_id)
    extracted = {
        "masked_upi_id": masked_upi or "Not provided",
        "payee_name": body.payee_name or "Not provided",
        "amount": body.amount,
        "request_type": body.request_type,
        "note_preview": redact_sensitive_text(body.note),
    }
    combined = (
        f"Request type: {body.request_type}\n"
        f"UPI ID: {masked_upi}\n"
        f"Payee: {body.payee_name}\n"
        f"Amount: {body.amount}\n"
        f"Note: {body.note}\n"
        f"Context: {body.raw_text}"
    )
    gemini = get_gemini_service()
    payload, source = gemini.analyze_text(
        content=combined,
        scan_type="UPI payment request",
        language=body.language,
        extra_context=extracted,
        demo_mode=body.demo_mode,
    )
    if body.request_type == "collect":
        has_collect_ws = any("collect" in ws.reason.lower() for ws in payload.warning_signs)
        if not has_collect_ws:
            payload.warning_signs.append(
                WarningSign(
                    evidence="UPI Collect Request",
                    reason="Collect requests pull money from your account when approved with a UPI PIN",
                    explanation="You never need to approve a collect request or enter your UPI PIN to receive a refund or payment.",
                    severity="high",
                )
            )
        if payload.risk_level == "LOW":
            payload.risk_level = "SUSPICIOUS"

    res = _to_scan_result(
        payload,
        scan_type="upi",
        source=source,
        redacted_preview=redact_sensitive_text(combined)[:500],
        extracted_details=extracted,
    )
    return _persist_if_allowed(user, res, body.save_to_history)


@router.post("/url", response_model=ScanResult)
def scan_url(body: URLScanRequest, user: CurrentUser) -> ScanResult:
    heuristics = inspect_url_heuristics(body.url)
    combined = f"URL: {body.url}\nContext: {body.context}"
    gemini = get_gemini_service()
    payload, source = gemini.analyze_text(
        content=combined,
        scan_type="URL and phishing check",
        language=body.language,
        extra_context={
            "domain": heuristics["domain"],
            "scheme": heuristics["scheme"],
            "is_shortener": heuristics["is_shortener"],
            "external_reputation_checked": False,
        },
        demo_mode=body.demo_mode,
    )

    existing_ev = {w.evidence.lower() for w in payload.warning_signs}
    for hw in heuristics["warnings"]:
        if hw.evidence.lower() not in existing_ev:
            payload.warning_signs.append(hw)
            existing_ev.add(hw.evidence.lower())

    high_count = sum(1 for w in payload.warning_signs if w.severity == "high")
    if high_count >= 1 and payload.risk_level in ("LOW", "INCONCLUSIVE"):
        payload.risk_level = "HIGH" if high_count >= 2 else "SUSPICIOUS"
    elif heuristics["warnings"] and payload.risk_level == "LOW":
        payload.risk_level = "SUSPICIOUS"

    payload.uncertainties.append(heuristics["external_reputation_note"])
    res = _to_scan_result(
        payload,
        scan_type="url",
        source=source,
        redacted_preview=redact_sensitive_text(body.url)[:500],
        extracted_details={
            "domain": heuristics["domain"],
            "scheme": heuristics["scheme"],
            "path": heuristics["path"],
            "is_shortener": heuristics["is_shortener"],
            "external_reputation_checked": False,
            "external_reputation_note": heuristics["external_reputation_note"],
        },
    )
    return _persist_if_allowed(user, res, body.save_to_history)


@router.post("/compare", response_model=CompareScansResponse)
def compare_scans(body: CompareScansRequest, _user: CurrentUser) -> CompareScansResponse:
    gemini = get_gemini_service()
    orig_payload, orig_src = gemini.analyze_text(
        content=body.original_content, scan_type="message comparison (original)", language=body.language
    )
    mod_payload, mod_src = gemini.analyze_text(
        content=body.modified_content, scan_type="message comparison (modified)", language=body.language
    )
    orig_res = _to_scan_result(
        orig_payload, "message", orig_src, redact_sensitive_text(body.original_content)[:500]
    )
    mod_res = _to_scan_result(
        mod_payload, "message", mod_src, redact_sensitive_text(body.modified_content)[:500]
    )

    orig_map = {w.reason.lower(): w for w in orig_res.warning_signs}
    mod_map = {w.reason.lower(): w for w in mod_res.warning_signs}

    added = [w for k, w in mod_map.items() if k not in orig_map]
    removed = [w for k, w in orig_map.items() if k not in mod_map]
    persisting = [w for k, w in mod_map.items() if k in orig_map]

    risk_shift = f"{orig_res.risk_level} -> {mod_res.risk_level}"
    return CompareScansResponse(
        original=orig_res,
        modified=mod_res,
        added_warning_signs=added,
        removed_warning_signs=removed,
        persisting_warning_signs=persisting,
        risk_shift=risk_shift,
    )
