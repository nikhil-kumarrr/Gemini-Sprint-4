"""Application configuration for FraudShield AI backend."""

from __future__ import annotations

from functools import lru_cache
from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_ROOT = BACKEND_ROOT.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=str(BACKEND_ROOT / ".env"),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "FraudShield AI API"
    app_version: str = "1.0.0"
    app_env: str = Field(default="development")

    gemini_api_key: str = Field(default="")
    gemini_model: str = Field(default="gemini-4-hydrogen")

    firebase_project_id: str = Field(default="geminisprint26del-4681")
    firebase_credentials_path: str = Field(default="")
    firestore_emulator_host: str = Field(default="")
    firebase_auth_emulator_host: str = Field(default="")

    enable_demo_mode: bool = Field(default=True)
    allow_guest_auth: bool = Field(default=True)

    allowed_origins: str = Field(
        default="http://localhost:3000,http://127.0.0.1:3000,http://localhost:8000,http://127.0.0.1:8000"
    )
    max_upload_mb: int = Field(default=5, ge=1, le=20)
    request_timeout_seconds: int = Field(default=25, ge=5, le=120)
    rate_limit_per_minute: int = Field(default=60, ge=5, le=600)

    ml_reference_dir: str = Field(default=str(WORKSPACE_ROOT / "ml-reference"))
    data_dir: str = Field(default=str(BACKEND_ROOT / "local_data"))

    @property
    def cors_origins(self) -> list[str]:
        origins = [o.strip() for o in self.allowed_origins.split(",") if o.strip()]
        return origins or ["http://localhost:3000"]

    @property
    def resolved_ml_dir(self) -> Path:
        raw = Path(self.ml_reference_dir)
        if raw.is_absolute():
            return raw
        return (BACKEND_ROOT / raw).resolve()

    @property
    def max_upload_bytes(self) -> int:
        return self.max_upload_mb * 1024 * 1024


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()
