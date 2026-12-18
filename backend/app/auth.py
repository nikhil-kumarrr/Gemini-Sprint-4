"""Firebase Authentication middleware and per-user guest/emulator support."""

from __future__ import annotations

import logging
import os
from dataclasses import dataclass
from typing import Annotated

from fastapi import Depends, Header, HTTPException, status

from app.config import get_settings

logger = logging.getLogger(__name__)

_firebase_app = None


@dataclass
class AuthenticatedUser:
    uid: str
    email: str | None = None
    display_name: str = "FraudShield User"
    is_guest: bool = False


def init_firebase_if_configured() -> bool:
    """Initialize firebase_admin once when credentials or emulator settings are present."""
    global _firebase_app
    if _firebase_app is not None:
        return True

    settings = get_settings()
    if settings.firestore_emulator_host:
        os.environ.setdefault("FIRESTORE_EMULATOR_HOST", settings.firestore_emulator_host)
    if settings.firebase_auth_emulator_host:
        os.environ.setdefault("FIREBASE_AUTH_EMULATOR_HOST", settings.firebase_auth_emulator_host)

    has_creds_file = bool(settings.firebase_credentials_path and os.path.exists(settings.firebase_credentials_path))
    has_emulator = bool(settings.firestore_emulator_host or settings.firebase_auth_emulator_host)
    if not (has_creds_file or has_emulator):
        return False

    try:
        import firebase_admin
        from firebase_admin import credentials

        if firebase_admin._apps:
            _firebase_app = firebase_admin.get_app()
            return True

        options = {"projectId": settings.firebase_project_id} if settings.firebase_project_id else None
        if has_creds_file:
            cred = credentials.Certificate(settings.firebase_credentials_path)
            _firebase_app = firebase_admin.initialize_app(cred, options=options)
        else:
            _firebase_app = firebase_admin.initialize_app(options=options)
        return True
    except Exception as exc:  # noqa: BLE001
        logger.warning("Firebase Admin init skipped/failed: %s", exc)
        return False


def get_current_user(
    authorization: Annotated[str | None, Header()] = None,
    x_guest_id: Annotated[str | None, Header()] = None,
) -> AuthenticatedUser:
    """Verify Firebase Bearer token or allow scoped guest identity when configured."""
    settings = get_settings()

    if authorization and authorization.startswith("Bearer "):
        token = authorization.removeprefix("Bearer ").strip()
        if token.startswith("guest:") and settings.allow_guest_auth:
            guest_uid = token.removeprefix("guest:").strip() or "guest-demo"
            if len(guest_uid) > 64 or "/" in guest_uid:
                raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid guest identifier")
            return AuthenticatedUser(uid=guest_uid, display_name="Guest User", is_guest=True)

        if init_firebase_if_configured():
            try:
                from firebase_admin import auth as fb_auth

                decoded = fb_auth.verify_id_token(token)
                return AuthenticatedUser(
                    uid=decoded["uid"],
                    email=decoded.get("email"),
                    display_name=decoded.get("name") or decoded.get("email") or "FraudShield User",
                    is_guest=decoded.get("firebase", {}).get("sign_in_provider") == "anonymous",
                )
            except Exception as exc:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail=f"Invalid or expired authentication token: {exc}",
                ) from exc

        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Firebase token verification is not configured for bearer tokens on this server.",
        )

    if settings.allow_guest_auth:
        guest_uid = (x_guest_id or "guest-local").strip()
        if not guest_uid or len(guest_uid) > 64 or "/" in guest_uid:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid guest identifier")
        return AuthenticatedUser(uid=guest_uid, display_name="Guest User", is_guest=True)

    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Authentication required.",
    )


CurrentUser = Annotated[AuthenticatedUser, Depends(get_current_user)]
