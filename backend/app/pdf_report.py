"""Downloadable PDF report generator using ReportLab."""

from __future__ import annotations

import io
from datetime import UTC, datetime
from typing import Any

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

from app.schemas import ADVISORY_DISCLAIMER


def _risk_color(risk_level: str) -> colors.Color:
    level = risk_level.upper()
    if level == "HIGH":
        return colors.HexColor("#DC2626")
    if level == "SUSPICIOUS":
        return colors.HexColor("#D97706")
    if level == "LOW":
        return colors.HexColor("#059669")
    return colors.HexColor("#4B5563")


def generate_scan_pdf(record: dict[str, Any]) -> bytes:
    """Render a FraudShield AI security assessment PDF from a stored scan record."""
    buffer = io.BytesIO()
    doc = SimpleDocTemplate(
        buffer,
        pagesize=A4,
        leftMargin=18 * mm,
        rightMargin=18 * mm,
        topMargin=18 * mm,
        bottomMargin=18 * mm,
        title="FraudShield AI Security Report",
    )

    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        "FS_Title",
        parent=styles["Heading1"],
        fontSize=20,
        textColor=colors.HexColor("#0F172A"),
        spaceAfter=4,
    )
    subtitle_style = ParagraphStyle(
        "FS_Sub",
        parent=styles["Normal"],
        fontSize=10,
        textColor=colors.HexColor("#475569"),
        spaceAfter=12,
    )
    h2_style = ParagraphStyle(
        "FS_H2",
        parent=styles["Heading2"],
        fontSize=13,
        textColor=colors.HexColor("#1E293B"),
        spaceBefore=10,
        spaceAfter=4,
    )
    body_style = ParagraphStyle(
        "FS_Body",
        parent=styles["Normal"],
        fontSize=10,
        leading=14,
        textColor=colors.HexColor("#1E293B"),
    )

    result = record.get("result") or record
    scan_id = record.get("scan_id", "unknown")
    report_id = f"FS-RPT-{scan_id}"
    timestamp = str(record.get("created_at") or datetime.now(UTC).isoformat())
    risk_level = str(record.get("risk_level", "INCONCLUSIVE")).upper()
    scan_type = str(record.get("scan_type", "message")).upper()
    category = str(record.get("category", "Assessment"))
    summary = str(record.get("summary", ""))
    explanation = str(result.get("explanation") or summary)
    masked_evidence = str(record.get("redacted_input_preview") or result.get("redacted_input_preview") or "N/A")
    analysis_source = str(record.get("analysis_source", "FraudShield AI"))
    warning_signs = result.get("warning_signs") or []
    actions = result.get("recommended_actions") or []

    story = [
        Paragraph("FraudShield AI — Security Assessment Report", title_style),
        Paragraph("Detect Smarter. Explain Better. Transact Safer.", subtitle_style),
    ]

    meta_table = Table(
        [
            ["Report ID", report_id],
            ["Timestamp (UTC)", timestamp],
            ["Scan Type", scan_type],
            ["Risk Category", f"{risk_level} — {category}"],
            ["Analysis Source", analysis_source],
        ],
        colWidths=[42 * mm, 130 * mm],
    )
    meta_table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (0, -1), colors.HexColor("#F1F5F9")),
                ("TEXTCOLOR", (0, 0), (-1, -1), colors.HexColor("#0F172A")),
                ("TEXTCOLOR", (1, 3), (1, 3), _risk_color(risk_level)),
                ("FONTNAME", (0, 0), (0, -1), "Helvetica-Bold"),
                ("FONTNAME", (1, 3), (1, 3), "Helvetica-Bold"),
                ("FONTSIZE", (0, 0), (-1, -1), 9.5),
                ("GRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#CBD5E1")),
                ("PADDING", (0, 0), (-1, -1), 6),
            ]
        )
    )
    story.append(meta_table)
    story.append(Spacer(1, 10))

    story.append(Paragraph("Masked Submitted Evidence", h2_style))
    story.append(Paragraph(masked_evidence.replace("&", "&amp;").replace("<", "&lt;"), body_style))

    story.append(Paragraph("Detected Warning Signs", h2_style))
    if warning_signs:
        for idx, ws in enumerate(warning_signs, start=1):
            ev = str(ws.get("evidence", "")).replace("&", "&amp;").replace("<", "&lt;")
            rs = str(ws.get("reason", "")).replace("&", "&amp;").replace("<", "&lt;")
            story.append(Paragraph(f"{idx}. <b>\"{ev}\"</b> — {rs}", body_style))
    else:
        story.append(Paragraph("No specific warning signs recorded.", body_style))

    story.append(Paragraph("AI / Security Explanation", h2_style))
    story.append(Paragraph(explanation.replace("&", "&amp;").replace("<", "&lt;"), body_style))

    story.append(Paragraph("Recommended Safety Actions", h2_style))
    if actions:
        for idx, act in enumerate(actions, start=1):
            story.append(Paragraph(f"{idx}. {str(act).replace('&', '&amp;').replace('<', '&lt;')}", body_style))
    else:
        story.append(Paragraph("Verify independently via your official bank or UPI app.", body_style))

    story.append(Spacer(1, 14))
    story.append(Paragraph(f"<b>Disclaimer:</b> {ADVISORY_DISCLAIMER}", subtitle_style))

    doc.build(story)
    return buffer.getvalue()
