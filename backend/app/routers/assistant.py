"""FraudShield Assistant conversational endpoint."""

from __future__ import annotations

import uuid

from fastapi import APIRouter

from app.auth import CurrentUser
from app.db import get_store
from app.gemini_service import VERIFIED_REPORTING_RESOURCES, get_gemini_service
from app.schemas import AssistantChatRequest, AssistantChatResponse

router = APIRouter(prefix="/api/v1/assistant", tags=["assistant"])

DEFAULT_SUGGESTIONS_EN = [
    "Why did you flag this message?",
    "Explain this in Hindi.",
    "What should I do if I already paid?",
    "How can I verify the sender safely?",
]

DEFAULT_SUGGESTIONS_HI = [
    "Yeh message suspicious kyun hai?",
    "Agar maine paise bhej diye toh kya karun?",
    "Sender ko safely kaise verify karun?",
    "Explain this in simple English.",
]


@router.post("/chat", response_model=AssistantChatResponse)
def assistant_chat(body: AssistantChatRequest, user: CurrentUser) -> AssistantChatResponse:
    store = get_store()
    conversation_id = body.conversation_id or f"conv_{uuid.uuid4().hex[:10]}"
    history = store.get_conversation_messages(user, conversation_id)

    scan_context = body.scan_context
    if scan_context is None and body.scan_id:
        rec = store.get_scan(user, body.scan_id)
        if rec:
            scan_context = rec.get("result") or rec

    gemini = get_gemini_service()
    reply, source = gemini.chat(
        message=body.message,
        history=history,
        scan_context=scan_context,
        language=body.language,
        demo_mode=body.demo_mode,
    )

    profile = store.get_profile(user)
    if body.save_history and profile.get("save_conversations", True):
        store.append_conversation_turn(user, conversation_id, body.message, reply)

    return AssistantChatResponse(
        conversation_id=conversation_id,
        reply=reply,
        language=body.language,
        analysis_source=source,
        suggested_questions=DEFAULT_SUGGESTIONS_HI if body.language == "hi" else DEFAULT_SUGGESTIONS_EN,
        verified_resources=VERIFIED_REPORTING_RESOURCES,
    )
