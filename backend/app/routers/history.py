"""Scan history, real-data analytics, and PDF report download endpoints."""

from __future__ import annotations

from collections import Counter, defaultdict
from datetime import UTC, datetime

from fastapi import APIRouter, HTTPException, Query, Response, status

from app.auth import CurrentUser
from app.db import get_store
from app.pdf_report import generate_scan_pdf
from app.schemas import AnalyticsResponse, HistoryListResponse, HistoryRecord

router = APIRouter(prefix="/api/v1", tags=["history-analytics-reports"])


@router.get("/history", response_model=HistoryListResponse)
def list_history(
    user: CurrentUser,
    search: str = Query(default=""),
    risk_level: str = Query(default=""),
    scan_type: str = Query(default=""),
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
) -> HistoryListResponse:
    store = get_store()
    items, total = store.list_scans(
        user, search=search, risk_level=risk_level, scan_type=scan_type, limit=limit, offset=offset
    )
    records = [HistoryRecord(**item) for item in items]
    return HistoryListResponse(items=records, total=total, limit=limit, offset=offset)


@router.get("/history/{scan_id}", response_model=HistoryRecord)
def get_history_item(scan_id: str, user: CurrentUser) -> HistoryRecord:
    rec = get_store().get_scan(user, scan_id)
    if rec is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan record not found")
    return HistoryRecord(**rec)


@router.delete("/history/{scan_id}")
def delete_history_item(scan_id: str, user: CurrentUser) -> dict:
    deleted = get_store().delete_scan(user, scan_id)
    if not deleted:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan record not found")
    return {"deleted": True, "scan_id": scan_id}


@router.delete("/history")
def clear_all_history(user: CurrentUser) -> dict:
    count = get_store().clear_history(user)
    return {"cleared": True, "deleted_count": count}


@router.get("/analytics", response_model=AnalyticsResponse)
def get_analytics(user: CurrentUser) -> AnalyticsResponse:
    items, _ = get_store().list_scans(user, limit=500, offset=0)

    risk_dist = Counter({"HIGH": 0, "SUSPICIOUS": 0, "LOW": 0, "INCONCLUSIVE": 0})
    cat_breakdown: Counter[str] = Counter()
    reason_counter: Counter[str] = Counter()
    daily_buckets: dict[str, int] = defaultdict(int)
    monthly_buckets: dict[str, int] = defaultdict(int)

    for item in items:
        rl = str(item.get("risk_level", "INCONCLUSIVE")).upper()
        risk_dist[rl] += 1
        cat_breakdown[str(item.get("category", "Uncategorized"))] += 1
        result = item.get("result") or {}
        for ws in result.get("warning_signs") or []:
            reason = ws.get("reason")
            if reason:
                reason_counter[reason] += 1
        created = str(item.get("created_at") or "")
        try:
            dt = datetime.fromisoformat(created)
        except ValueError:
            dt = datetime.now(UTC)
        daily_buckets[dt.strftime("%Y-%m-%d")] += 1
        monthly_buckets[dt.strftime("%Y-%m")] += 1

    weekly_activity = [{"date": k, "count": v} for k, v in sorted(daily_buckets.items())[-7:]]
    monthly_activity = [{"month": k, "count": v} for k, v in sorted(monthly_buckets.items())[-6:]]
    top_warnings = [{"reason": r, "count": c} for r, c in reason_counter.most_common(5)]

    recommendations: list[str] = []
    if risk_dist["HIGH"] > 0:
        recommendations.append(
            "You have encountered high-risk items. Always verify urgent KYC or payment alerts directly inside your official banking app."
        )
    if any("upi" in str(i.get("scan_type", "")).lower() or "qr" in str(i.get("scan_type", "")).lower() for i in items):
        recommendations.append(
            "Remember: receiving money or a refund on UPI never requires entering your UPI PIN or scanning a QR code."
        )
    if not recommendations:
        recommendations.append(
            "Run scans on suspicious SMS, WhatsApp screenshots, QR payloads, and URLs to build your personal fraud awareness profile."
        )

    return AnalyticsResponse(
        total_scans=len(items),
        high_risk_count=risk_dist["HIGH"],
        suspicious_count=risk_dist["SUSPICIOUS"],
        low_risk_count=risk_dist["LOW"],
        inconclusive_count=risk_dist["INCONCLUSIVE"],
        weekly_activity=weekly_activity,
        monthly_activity=monthly_activity,
        risk_distribution=dict(risk_dist),
        category_breakdown=dict(cat_breakdown.most_common(8)),
        top_warning_signs=top_warnings,
        recommendations=recommendations,
    )


@router.get("/reports/{scan_id}")
def download_pdf_report(scan_id: str, user: CurrentUser) -> Response:
    rec = get_store().get_scan(user, scan_id)
    if rec is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan record not found")
    pdf_bytes = generate_scan_pdf(rec)
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="fraudshield-report-{scan_id}.pdf"'
        },
    )
