"""FastAPI entrypoint for FraudShield AI."""

from __future__ import annotations

import logging
import time
from collections import defaultdict, deque

from fastapi import FastAPI, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import get_settings
from app.routers import assistant, health, history, ml, profile, scans

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s: %(message)s",
)

settings = get_settings()

app = FastAPI(
    title="FraudShield AI API",
    version=settings.app_version,
    description=(
        "Advisory financial security API combining the preserved scikit-learn "
        "ULB Credit Card Fraud Detection model with Google Gemini multimodal analysis, "
        "threshold evaluation, QR/UPI/URL verification, PDF reports, and Firebase persistence."
    ),
    docs_url="/docs",
    redoc_url="/redoc",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# In-memory sliding window rate limiter keyed by client IP
_rate_buckets: dict[str, deque[float]] = defaultdict(deque)


@app.middleware("http")
async def rate_limit_middleware(request: Request, call_next):
    if request.url.path in ("/health", "/ready", "/docs", "/openapi.json"):
        return await call_next(request)

    client_ip = request.client.host if request.client else "unknown"
    now = time.monotonic()
    window = 60.0
    limit = get_settings().rate_limit_per_minute
    q = _rate_buckets[client_ip]
    while q and now - q[0] > window:
        q.popleft()
    if len(q) >= limit:
        return JSONResponse(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            content={"detail": "Rate limit exceeded. Please retry shortly."},
        )
    q.append(now)
    return await call_next(request)


app.include_router(health.router)
app.include_router(ml.router)
app.include_router(scans.router)
app.include_router(assistant.router)
app.include_router(history.router)
app.include_router(profile.router)
