"""User profile, preferences, and account deletion endpoints."""

from __future__ import annotations

from fastapi import APIRouter

from app.auth import CurrentUser
from app.db import get_store
from app.schemas import ProfileResponse, ProfileUpdateRequest

router = APIRouter(prefix="/api/v1", tags=["profile"])


@router.get("/profile", response_model=ProfileResponse)
def get_profile(user: CurrentUser) -> ProfileResponse:
    data = get_store().get_profile(user)
    return ProfileResponse(**data)


@router.patch("/profile", response_model=ProfileResponse)
def update_profile(body: ProfileUpdateRequest, user: CurrentUser) -> ProfileResponse:
    updated = get_store().update_profile(user, body.model_dump())
    return ProfileResponse(**updated)


@router.delete("/account")
def delete_account(user: CurrentUser) -> dict:
    get_store().delete_account_data(user)
    return {"deleted": True, "uid": user.uid}
