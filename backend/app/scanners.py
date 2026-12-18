"""Deterministic redaction, QR/UPI parsing, URL phishing checks, and rule-based heuristics."""

from __future__ import annotations

import ipaddress
import re
from typing import Any
from urllib.parse import parse_qs, unquote, urlparse

from app.schemas import GeminiScanPayload, LanguageCode, WarningSign

URL_SHORTENERS = {
    "bit.ly",
    "tinyurl.com",
    "t.co",
    "goo.gl",
    "ow.ly",
    "is.gd",
    "buff.ly",
    "cutt.ly",
    "rb.gy",
    "shorturl.at",
    "tiny.cc",
}

KNOWN_BRAND_TOKENS = [
    "sbi",
    "hdfc",
    "icici",
    "axis",
    "kotak",
    "paytm",
    "phonepe",
    "gpay",
    "googlepay",
    "bhim",
    "npci",
    "rbi",
    "uidai",
    "aadhaar",
    "income-tax",
    "incometax",
]

OFFICIAL_DOMAIN_ALLOWLIST = {
    "onlinesbi.sbi",
    "sbi.co.in",
    "hdfcbank.com",
    "icicibank.com",
    "axisbank.com",
    "kotak.com",
    "paytm.com",
    "phonepe.com",
    "pay.google.com",
    "npci.org.in",
    "rbi.org.in",
    "uidai.gov.in",
    "incometax.gov.in",
}

MESSAGE_RULES: list[tuple[str, str, str, str, str]] = [
    (
        r"\b(blocked|suspended|deactivated|frozen|closed|terminated)\b.{0,40}\b(account|card|upi|sim|kyc|today|immediately|within\s*\d+\s*(min|minute|hour|hr)s?)\b|\b(within\s*\d+\s*(min|minute|hour)s?|immediately|urgent|act\s*now|last\s*chance)\b",
        "Artificial urgency / account suspension threat",
        "Legitimate banks do not threaten instant account blockage to force a quick payment or link click.",
        "high",
        "Potential Phishing",
    ),
    (
        r"\b(kyc|re-?kyc|pan\s*update|aadhaar\s*update|verify\s*account)\b",
        "Potential financial institution impersonation (KYC pretext)",
        "Scammers commonly use fake KYC expiry alerts to steal credentials or trigger fraudulent transfers.",
        "high",
        "Fake KYC Scam",
    ),
    (
        r"\b(pay|send|transfer|deposit|fee|charge|processing\s*fee)\b.{0,25}(₹|rs\.?|inr|\$)?\s*\d+",
        "Unexpected financial demand",
        "Unsolicited requests asking you to pay a verification, refund, or unlocking fee are a major red flag.",
        "high",
        "Unexpected Payment Demand",
    ),
    (
        r"\b(otp|pin|cvv|mpin|upi\s*pin|password|atm\s*pin)\b",
        "Sensitive credential solicitation",
        "Never share OTPs, PINs, passwords, or CVVs. No bank or support agent legitimately asks for them.",
        "high",
        "Credential Harvesting",
    ),
    (
        r"\b(won|winner|lottery|prize|jackpot|cashback\s*won|reward\s*claim|lucky\s*draw)\b",
        "Unsolicited prize / lottery lure",
        "Unexpected prize or lottery claims asking for personal details or fees are classic advance-fee scams.",
        "high",
        "Lottery / Prize Scam",
    ),
    (
        r"\b(refund|cashback|reversal)\b.{0,40}\b(approve|collect|scan\s*qr|enter\s*pin|click|link)\b",
        "Suspicious refund or collect-request pretext",
        "Receiving money via UPI never requires entering your UPI PIN or approving a collect request.",
        "high",
        "Refund Scam",
    ),
    (
        r"\b(customer\s*care|helpline|support\s*desk|anydesk|teamviewer|quicksupport|rustdesk)\b",
        "Potential fake customer support or remote-access request",
        "Never install screen-sharing apps or call unverified support numbers from SMS/WhatsApp messages.",
        "medium",
        "Fake Customer Support",
    ),
    (
        r"https?://\S+",
        "Embedded external link",
        "Avoid tapping links in unsolicited financial messages; navigate directly via your official banking app.",
        "medium",
        "Potential Phishing",
    ),
]


def redact_sensitive_text(text: str) -> str:
    """Mask OTPs, PINs, CVVs, card numbers, emails, phone numbers, and UPI handles before storage/logging."""
    if not text:
        return ""
    masked = text
    # Mask explicit OTP / PIN / CVV numbers first
    masked = re.sub(
        r"(?i)\b(otp|pin|mpin|cvv|password)\b(\s*[:=-]?\s*)([a-z0-9]{3,12})",
        r"\1\2[REDACTED]",
        masked,
    )
    # Mask Indian mobile numbers (+91 / 10-digit) before card sequences so +91 98xxxxxxxx doesn't look like 12 digits
    masked = re.sub(
        r"(?<!\d)(?:\+91[- ]?)?([6-9]\d{9})(?!\d)",
        lambda m: f"******{m.group(1)[-4:]}",
        masked,
    )
    # Mask 12-19 digit card/account sequences without consuming trailing space
    masked = re.sub(
        r"\b\d(?:[ -]?\d){11,18}\b",
        lambda m: f"****-****-****-{re.sub(r'[^0-9]', '', m.group(0))[-4:]}",
        masked,
    )
    # Mask UPI IDs partially: keep 2 chars + domain
    masked = re.sub(
        r"\b([a-zA-Z0-9._-]{2})[a-zA-Z0-9._-]*(@[a-zA-Z]{2,20})\b",
        r"\1***\2",
        masked,
    )
    return masked


def mask_upi_id(upi_id: str) -> str:
    upi_id = (upi_id or "").strip()
    if "@" not in upi_id:
        return upi_id
    user, handle = upi_id.split("@", 1)
    if len(user) <= 2:
        masked_user = "*" * len(user)
    else:
        masked_user = f"{user[:2]}{'*' * max(2, len(user) - 4)}{user[-2:] if len(user) > 4 else ''}"
    return f"{masked_user}@{handle}"


def analyze_message_rules(
    content: str, language: LanguageCode = "en", source_label: str = "Local Rule-Based Analysis"
) -> tuple[GeminiScanPayload, str]:
    """Deterministic pattern matcher used both for local signal extraction and offline fallback."""
    findings: list[WarningSign] = []
    categories: list[str] = []
    seen_evidence: set[str] = set()

    for pattern, reason, explanation, severity, category in MESSAGE_RULES:
        for match in re.finditer(pattern, content, flags=re.IGNORECASE):
            snippet = match.group(0).strip()
            key = snippet.lower()
            if snippet and key not in seen_evidence:
                seen_evidence.add(key)
                findings.append(
                    WarningSign(
                        evidence=snippet[:200],
                        reason=reason,
                        explanation=explanation,
                        severity=severity,  # type: ignore[arg-type]
                    )
                )
                categories.append(category)
            if len(findings) >= 6:
                break

    high_count = sum(1 for f in findings if f.severity == "high")
    if high_count >= 2 or (high_count >= 1 and len(findings) >= 2):
        risk_level = "HIGH"
    elif len(findings) >= 1:
        risk_level = "SUSPICIOUS"
    else:
        risk_level = "LOW"

    primary_category = categories[0] if categories else "No Obvious Scam Phrases Detected"
    if risk_level == "HIGH":
        summary = "Multiple high-risk scam indicators detected in the submitted text."
        en_expl = (
            "The message combines urgency, financial demands, or impersonation cues commonly "
            "seen in phishing and payment scams. Do not click links, share OTPs/PINs, or transfer money."
        )
        hi_expl = (
            "Is message me jaldi karne ka dabav, paise ki maang, ya nakli bank/KYC jaise khatarnak "
            "sanket mile hain. Kisi link par click na karein, OTP/PIN share na karein, aur payment na bhejein."
        )
    elif risk_level == "SUSPICIOUS":
        summary = "At least one suspicious indicator requires independent verification."
        en_expl = (
            "Parts of this message warrant caution. Verify the sender directly through an official "
            "banking app or helpline before acting."
        )
        hi_expl = (
            "Is message me kuch sandigdh sanket hain. Koi bhi kadam uthane se pehle apne official "
            "bank app ya verified helpline se jaanch karein."
        )
    else:
        summary = "No common scam keywords matched, though absence of keywords does not guarantee safety."
        en_expl = (
            "Our local rule checks did not find classic scam phrases. Always confirm the sender identity "
            "and payment details independently before transacting."
        )
        hi_expl = (
            "Local rules me koi aam scam shabd nahi mila, lekin iska matlab ye nahi ki message 100% surakshit hai. "
            "Paise bhejne se pehle sender ko khud verify karein."
        )

    checklist = [
        "Open your official bank or UPI app directly (never via links in SMS/WhatsApp).",
        "Check if the sender ID or domain matches the official institution.",
        "Confirm no OTP, UPI PIN, or screen-sharing app is being requested.",
        "If unsure, call the official number printed on the back of your bank card or official website.",
    ]
    actions = [
        "Do not send money, enter your UPI PIN, or tap embedded links.",
        "Block and report the sender if unsolicited.",
        "If you already shared credentials or paid, contact your bank immediately and report at cybercrime.gov.in or 1930 (India).",
    ]
    uncertainties = [
        "Rule-based analysis inspects surface text patterns and cannot verify live bank records or sender identity.",
    ]

    payload = GeminiScanPayload(
        risk_level=risk_level,  # type: ignore[arg-type]
        category=primary_category,
        summary=summary,
        explanation=hi_expl if language == "hi" else en_expl,
        hindi_explanation=hi_expl,
        warning_signs=findings,
        recommended_actions=actions,
        verification_checklist=checklist,
        uncertainties=uncertainties,
        language=language,
    )
    return payload, source_label


def parse_qr_payload(raw_payload: str) -> dict[str, Any]:
    """Safely parse QR payload (UPI URI, URL, or raw text) without executing or fetching anything."""
    raw = (raw_payload or "").strip()
    lower = raw.lower()

    if lower.startswith(("upi://pay", "upi://mandate")):
        parsed = urlparse(raw)
        params = {k.lower(): unquote(v[0]) for k, v in parse_qs(parsed.query).items() if v}
        pa = params.get("pa", "")
        pn = params.get("pn", "")
        am = params.get("am", "")
        tn = params.get("tn", "")
        mc = params.get("mc", "")
        tr = params.get("tr", "")
        mode = params.get("mode", "")
        return {
            "payload_type": "upi_mandate" if lower.startswith("upi://mandate") else "upi_payment",
            "destination": mask_upi_id(pa) if pa else "Not specified",
            "masked_upi_id": mask_upi_id(pa) if pa else None,
            "upi_handle": pa.split("@", 1)[1] if "@" in pa else None,
            "payee_name": pn or "Not specified",
            "requested_amount": am or "Not specified",
            "payment_description": tn or "Not specified",
            "merchant_code": mc or None,
            "transaction_ref": tr or None,
            "mode": mode or None,
            "merchant_verified": False,
            "raw_preview": redact_sensitive_text(raw),
        }

    if lower.startswith(("http://", "https://")):
        url_info = inspect_url_heuristics(raw)
        return {
            "payload_type": "url",
            "destination": url_info["domain"],
            "masked_upi_id": None,
            "requested_amount": None,
            "payment_description": None,
            "merchant_verified": False,
            "url_analysis": url_info,
            "raw_preview": redact_sensitive_text(raw),
        }

    return {
        "payload_type": "text",
        "destination": "Plain text / non-UPI payload",
        "masked_upi_id": None,
        "requested_amount": None,
        "payment_description": redact_sensitive_text(raw[:160]),
        "merchant_verified": False,
        "raw_preview": redact_sensitive_text(raw),
    }


def _contains_non_ascii(value: str) -> bool:
    return any(ord(ch) > 127 for ch in value)


def inspect_url_heuristics(raw_url: str) -> dict[str, Any]:
    """Perform safe local URL validation and phishing heuristic checks without visiting the URL."""
    candidate = raw_url.strip()
    if "://" not in candidate:
        candidate = f"https://{candidate}"
    parsed = urlparse(candidate)
    host = (parsed.hostname or "").lower()
    scheme = parsed.scheme.lower()

    warnings: list[WarningSign] = []
    if not host or "." not in host:
        warnings.append(
            WarningSign(
                evidence=raw_url[:160],
                reason="Malformed or incomplete URL",
                explanation="The submitted link does not contain a valid domain name.",
                severity="medium",
            )
        )

    if scheme == "http":
        warnings.append(
            WarningSign(
                evidence="http://",
                reason="Unencrypted HTTP link",
                explanation="Financial institutions use HTTPS. Plain HTTP links do not encrypt traffic.",
                severity="medium",
            )
        )

    if host:
        # IP literal check
        try:
            ipaddress.ip_address(host)
            warnings.append(
                WarningSign(
                    evidence=host,
                    reason="Raw IP address used instead of domain",
                    explanation="Legitimate banks rarely serve payment/KYC portals from bare IP addresses.",
                    severity="high",
                )
            )
        except ValueError:
            pass

        if host in URL_SHORTENERS:
            warnings.append(
                WarningSign(
                    evidence=host,
                    reason="URL shortener hides final destination",
                    explanation="Shortened URLs mask where a link leads and are frequently used in phishing.",
                    severity="medium",
                )
            )

        if _contains_non_ascii(host) or "xn--" in host:
            warnings.append(
                WarningSign(
                    evidence=host,
                    reason="Lookalike / Punycode domain characters",
                    explanation="Non-ASCII or xn-- Punycode domains can mimic legitimate brand names visually.",
                    severity="high",
                )
            )

        if "@" in parsed.netloc:
            warnings.append(
                WarningSign(
                    evidence=parsed.netloc[:120],
                    reason="Misleading @ credential prefix in URL",
                    explanation="The part before '@' is ignored as a username, directing you to a different domain.",
                    severity="high",
                )
            )

        labels = [lbl for lbl in host.split(".") if lbl]
        reg_domain = ".".join(labels[-2:]) if len(labels) >= 2 else host
        subdomains = ".".join(labels[:-2]) if len(labels) > 2 else ""

        for brand in KNOWN_BRAND_TOKENS:
            if brand in host and reg_domain not in OFFICIAL_DOMAIN_ALLOWLIST:
                if brand in subdomains:
                    reason = "Misleading brand name in subdomain"
                else:
                    reason = "Possible brand-impersonating domain"
                warnings.append(
                    WarningSign(
                        evidence=host,
                        reason=reason,
                        explanation=f"Domain contains '{brand}' but is not a recognized official domain ({reg_domain}).",
                        severity="high",
                    )
                )
                break

        if len(labels) >= 4:
            warnings.append(
                WarningSign(
                    evidence=host,
                    reason="Excessive subdomain nesting",
                    explanation="Deeply nested subdomains are often used to make fraudulent links look official.",
                    severity="medium",
                )
            )

        for suspicious_kw in ("kyc", "verify", "refund", "login", "secure-update", "claim", "reward"):
            if (
                (suspicious_kw in parsed.path.lower() or suspicious_kw in host)
                and reg_domain not in OFFICIAL_DOMAIN_ALLOWLIST
            ):
                warnings.append(
                    WarningSign(
                        evidence=f"{host}{parsed.path[:60]}",
                        reason="Phishing-related keyword in unverified URL",
                        explanation=f"Found '{suspicious_kw}' in an unverified domain or path.",
                        severity="medium",
                    )
                )
                break

    return {
        "normalized_url": candidate,
        "scheme": scheme,
        "domain": host,
        "path": parsed.path or "/",
        "is_shortener": host in URL_SHORTENERS,
        "external_reputation_checked": False,
        "external_reputation_note": "External threat-intelligence reputation lookup is unavailable offline; results reflect local structural analysis and AI assessment.",
        "warnings": warnings,
    }
