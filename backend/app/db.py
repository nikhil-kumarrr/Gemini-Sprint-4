"""Data persistence layer: Cloud Firestore (with emulator support) and safe local JSON store."""

from __future__ import annotations

import json
import logging
import threading
import uuid
from datetime import UTC, datetime
from pathlib import Path
from typing import Any

from app.auth import AuthenticatedUser, init_firebase_if_configured
from app.config import get_settings
from app.scanners import redact_sensitive_text

logger = logging.getLogger(__name__)


def _utc_now() -> datetime:
    return datetime.now(UTC)


def _iso_now() -> str:
    return _utc_now().isoformat()


class DataStore:
    """Per-user isolated persistence using Firestore when available, else local JSON files."""

    def __init__(self, data_dir: Path | None = None) -> None:
        settings = get_settings()
        self.data_dir = data_dir or Path(settings.data_dir)
        self.data_dir.mkdir(parents=True, exist_ok=True)
        self._lock = threading.Lock()
        self._firestore_client = None

    def _get_firestore(self):
        if self._firestore_client is not None:
            return self._firestore_client
        if init_firebase_if_configured():
            try:
                from firebase_admin import firestore

                self._firestore_client = firestore.client()
                return self._firestore_client
            except Exception as exc:  # noqa: BLE001
                logger.warning("Firestore client unavailable, using local store: %s", exc)
        return None

    def _user_file(self, uid: str) -> Path:
        safe_uid = "".join(ch for ch in uid if ch.isalnum() or ch in ("-", "_")) or "guest"
        return self.data_dir / f"user_{safe_uid}.json"

    def _read_local(self, uid: str) -> dict[str, Any]:
        path = self._user_file(uid)
        if not path.exists():
            return {
                "profile": {
                    "uid": uid,
                    "email": None,
                    "display_name": "FraudShield User",
                    "is_guest": True,
                    "preferred_language": "en",
                    "theme_mode": "light",
                    "data_retention_days": 30,
                    "save_scan_history": True,
                    "save_conversations": True,
                    "biometric_lock_enabled": False,
                    "notifications_enabled": True,
                },
                "scans": {},
                "conversations": {},
                "reports": {},
                "quizProgress": {},
            }
        return json.loads(path.read_text(encoding="utf-8"))

    def _write_local(self, uid: str, payload: dict[str, Any]) -> None:
        path = self._user_file(uid)
        path.write_text(json.dumps(payload, indent=2, default=str), encoding="utf-8")

    # ---------------- Profile & Preferences ----------------

    def get_profile(self, user: AuthenticatedUser) -> dict[str, Any]:
        fs = self._get_firestore()
        if fs is not None:
            user_ref = fs.collection("users").document(user.uid)
            pref_ref = user_ref.collection("preferences").document("default")
            user_doc = user_ref.get()
            pref_doc = pref_ref.get()
            base = user_doc.to_dict() if user_doc.exists else {}
            prefs = pref_doc.to_dict() if pref_doc.exists else {}
            merged = {
                "uid": user.uid,
                "email": user.email or base.get("email"),
                "display_name": base.get("display_name") or user.display_name,
                "is_guest": user.is_guest,
                "preferred_language": prefs.get("preferred_language", "en"),
                "theme_mode": prefs.get("theme_mode", "light"),
                "data_retention_days": prefs.get("data_retention_days", 30),
                "save_scan_history": prefs.get("save_scan_history", True),
                "save_conversations": prefs.get("save_conversations", True),
                "biometric_lock_enabled": prefs.get("biometric_lock_enabled", False),
                "notifications_enabled": prefs.get("notifications_enabled", True),
            }
            if not user_doc.exists:
                user_ref.set({"uid": user.uid, "email": user.email, "display_name": merged["display_name"], "updated_at": _iso_now()}, merge=True)
            return merged

        with self._lock:
            data = self._read_local(user.uid)
            profile = data["profile"]
            profile["uid"] = user.uid
            if user.email:
                profile["email"] = user.email
            profile["is_guest"] = user.is_guest
            self._write_local(user.uid, data)
            return dict(profile)

    def update_profile(self, user: AuthenticatedUser, updates: dict[str, Any]) -> dict[str, Any]:
        clean_updates = {k: v for k, v in updates.items() if v is not None}
        fs = self._get_firestore()
        if fs is not None:
            user_ref = fs.collection("users").document(user.uid)
            pref_ref = user_ref.collection("preferences").document("default")
            if "display_name" in clean_updates:
                user_ref.set({"display_name": clean_updates["display_name"], "updated_at": _iso_now()}, merge=True)
            pref_keys = {
                "preferred_language",
                "theme_mode",
                "data_retention_days",
                "save_scan_history",
                "save_conversations",
                "biometric_lock_enabled",
                "notifications_enabled",
            }
            pref_updates = {k: v for k, v in clean_updates.items() if k in pref_keys}
            if pref_updates:
                pref_ref.set(pref_updates, merge=True)
            return self.get_profile(user)

        with self._lock:
            data = self._read_local(user.uid)
            data["profile"].update(clean_updates)
            self._write_local(user.uid, data)
            return dict(data["profile"])

    # ---------------- Scans & Reports ----------------

    def save_scan(self, user: AuthenticatedUser, scan_payload: dict[str, Any]) -> dict[str, Any]:
        scan_id = scan_payload.get("scan_id") or f"scan_{uuid.uuid4().hex[:12]}"
        created_at = scan_payload.get("created_at") or _iso_now()
        if isinstance(created_at, datetime):
            created_at = created_at.isoformat()

        record = {
            "scan_id": scan_id,
            "uid": user.uid,
            "scan_type": scan_payload["scan_type"],
            "risk_level": scan_payload["risk_level"],
            "category": scan_payload["category"],
            "summary": redact_sensitive_text(scan_payload["summary"]),
            "analysis_source": scan_payload["analysis_source"],
            "language": scan_payload.get("language", "en"),
            "redacted_input_preview": redact_sensitive_text(scan_payload.get("redacted_input_preview", "")),
            "result": scan_payload,
            "created_at": created_at,
        }
        record["result"]["scan_id"] = scan_id
        record["result"]["created_at"] = created_at

        fs = self._get_firestore()
        if fs is not None:
            user_ref = fs.collection("users").document(user.uid)
            user_ref.collection("scans").document(scan_id).set(record)
            user_ref.collection("reports").document(scan_id).set(
                {
                    "report_id": f"rep_{scan_id}",
                    "scan_id": scan_id,
                    "uid": user.uid,
                    "created_at": created_at,
                }
            )
            return record

        with self._lock:
            data = self._read_local(user.uid)
            data["scans"][scan_id] = record
            data["reports"][scan_id] = {
                "report_id": f"rep_{scan_id}",
                "scan_id": scan_id,
                "created_at": created_at,
            }
            self._write_local(user.uid, data)
            return record

    def list_scans(
        self,
        user: AuthenticatedUser,
        search: str = "",
        risk_level: str = "",
        scan_type: str = "",
        limit: int = 20,
        offset: int = 0,
    ) -> tuple[list[dict[str, Any]], int]:
        fs = self._get_firestore()
        if fs is not None:
            docs = (
                fs.collection("users")
                .document(user.uid)
                .collection("scans")
                .order_by("created_at", direction="DESCENDING")
                .stream()
            )
            items = [d.to_dict() for d in docs]
        else:
            with self._lock:
                data = self._read_local(user.uid)
                items = list(data["scans"].values())
            items.sort(key=lambda r: r.get("created_at", ""), reverse=True)

        if risk_level:
            items = [i for i in items if i.get("risk_level", "").upper() == risk_level.upper()]
        if scan_type:
            items = [i for i in items if i.get("scan_type", "").lower() == scan_type.lower()]
        if search:
            q = search.lower()
            items = [
                i
                for i in items
                if q in i.get("summary", "").lower()
                or q in i.get("category", "").lower()
                or q in i.get("redacted_input_preview", "").lower()
            ]

        total = len(items)
        return items[offset : offset + limit], total

    def get_scan(self, user: AuthenticatedUser, scan_id: str) -> dict[str, Any] | None:
        fs = self._get_firestore()
        if fs is not None:
            doc = fs.collection("users").document(user.uid).collection("scans").document(scan_id).get()
            if not doc.exists:
                return None
            rec = doc.to_dict()
            if rec.get("uid") != user.uid:
                return None
            return rec

        with self._lock:
            data = self._read_local(user.uid)
            rec = data["scans"].get(scan_id)
            if rec and rec.get("uid") == user.uid:
                return rec
            return None

    def delete_scan(self, user: AuthenticatedUser, scan_id: str) -> bool:
        fs = self._get_firestore()
        if fs is not None:
            ref = fs.collection("users").document(user.uid).collection("scans").document(scan_id)
            if not ref.get().exists:
                return False
            ref.delete()
            return True

        with self._lock:
            data = self._read_local(user.uid)
            if scan_id not in data["scans"]:
                return False
            del data["scans"][scan_id]
            data["reports"].pop(scan_id, None)
            self._write_local(user.uid, data)
            return True

    def clear_history(self, user: AuthenticatedUser) -> int:
        fs = self._get_firestore()
        if fs is not None:
            scans_ref = fs.collection("users").document(user.uid).collection("scans")
            docs = list(scans_ref.stream())
            for d in docs:
                d.reference.delete()
            return len(docs)

        with self._lock:
            data = self._read_local(user.uid)
            count = len(data["scans"])
            data["scans"] = {}
            data["reports"] = {}
            self._write_local(user.uid, data)
            return count

    # ---------------- Conversations ----------------

    def get_conversation_messages(
        self, user: AuthenticatedUser, conversation_id: str
    ) -> list[dict[str, str]]:
        fs = self._get_firestore()
        if fs is not None:
            msgs = (
                fs.collection("users")
                .document(user.uid)
                .collection("conversations")
                .document(conversation_id)
                .collection("messages")
                .order_by("created_at")
                .stream()
            )
            return [{"role": m.to_dict()["role"], "content": m.to_dict()["content"]} for m in msgs]

        with self._lock:
            data = self._read_local(user.uid)
            convo = data["conversations"].get(conversation_id, {})
            return list(convo.get("messages", []))

    def append_conversation_turn(
        self,
        user: AuthenticatedUser,
        conversation_id: str,
        user_msg: str,
        assistant_msg: str,
    ) -> None:
        now = _iso_now()
        safe_user_msg = redact_sensitive_text(user_msg)
        fs = self._get_firestore()
        if fs is not None:
            conv_ref = (
                fs.collection("users")
                .document(user.uid)
                .collection("conversations")
                .document(conversation_id)
            )
            conv_ref.set({"conversation_id": conversation_id, "updated_at": now}, merge=True)
            conv_ref.collection("messages").add({"role": "user", "content": safe_user_msg, "created_at": now})
            conv_ref.collection("messages").add({"role": "assistant", "content": assistant_msg, "created_at": _iso_now()})
            return

        with self._lock:
            data = self._read_local(user.uid)
            conv = data["conversations"].setdefault(
                conversation_id, {"conversation_id": conversation_id, "messages": []}
            )
            conv["messages"].append({"role": "user", "content": safe_user_msg, "created_at": now})
            conv["messages"].append({"role": "assistant", "content": assistant_msg, "created_at": now})
            self._write_local(user.uid, data)

    # ---------------- Account Deletion ----------------

    def delete_account_data(self, user: AuthenticatedUser) -> None:
        fs = self._get_firestore()
        if fs is not None:
            user_ref = fs.collection("users").document(user.uid)
            for sub in ("scans", "preferences", "reports", "quizProgress"):
                for doc in user_ref.collection(sub).stream():
                    doc.reference.delete()
            for conv in user_ref.collection("conversations").stream():
                for msg in conv.reference.collection("messages").stream():
                    msg.reference.delete()
                conv.reference.delete()
            user_ref.delete()
            return

        with self._lock:
            path = self._user_file(user.uid)
            if path.exists():
                path.unlink()


_store: DataStore | None = None


def get_store() -> DataStore:
    global _store
    if _store is None:
        _store = DataStore()
    return _store
