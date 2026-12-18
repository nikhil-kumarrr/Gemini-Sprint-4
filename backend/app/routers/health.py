"""Health and readiness endpoints."""

from __future__ import annotations

from fastapi import APIRouter

from app.config import get_settings
from app.gemini_service import get_gemini_service
from app.ml_engine import get_ml_engine

router = APIRouter(tags=["health"])


@router.get("/health")
def health() -> dict:
    settings = get_settings()
    return {
        "status": "ok",
        "service": settings.app_name,
        "version": settings.app_version,
        "environment": settings.app_env,
    }


@router.get("/ready")
def ready() -> dict:
    ml_ready = False
    try:
        engine = get_ml_engine()
        ml_ready = len(engine.feature_columns) == 30
    except Exception:  # noqa: BLE001
        ml_ready = False

    gemini = get_gemini_service()
    return {
        "status": "ready" if ml_ready else "degraded",
        "ml_model_loaded": ml_ready,
        "gemini_configured": gemini.is_configured,
        "demo_mode_enabled": get_settings().enable_demo_mode,
    }
