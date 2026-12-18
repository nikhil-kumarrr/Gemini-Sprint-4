"""ML Transaction Lab endpoints using the preserved Credit-Card-Fraud-Detection pipeline."""

from __future__ import annotations

from typing import Literal

from fastapi import APIRouter, HTTPException, Query

from app.auth import CurrentUser
from app.db import get_store
from app.gemini_service import get_gemini_service
from app.ml_engine import MODEL_LIMITATIONS, get_ml_engine
from app.schemas import (
    MLPredictRequest,
    MLPredictResponse,
    ModelInfoResponse,
    TransactionSample,
)
from app.threshold_eval import get_holdout_threshold_evaluation

router = APIRouter(prefix="/api/v1", tags=["ml-lab"])


@router.get("/model/info", response_model=ModelInfoResponse)
def model_info() -> ModelInfoResponse:
    engine = get_ml_engine()
    eval_report = get_holdout_threshold_evaluation()
    total = len(engine.dataset)
    frauds = int(engine.dataset["Class"].sum())
    return ModelInfoResponse(
        model_name="LogisticRegression (Balanced Undersampling on ULB Credit Card Dataset)",
        dataset_name="ULB Credit Card Fraud Detection (Sept 2013)",
        dataset_transactions=total,
        dataset_frauds=frauds,
        dataset_prevalence_pct=round((frauds / total) * 100.0, 4) if total else 0.0,
        feature_count=len(engine.feature_columns),
        feature_columns=engine.feature_columns,
        default_threshold=0.5,
        limitations=MODEL_LIMITATIONS,
        threshold_evaluation=eval_report,
    )


@router.get("/transactions/samples", response_model=list[TransactionSample])
def transaction_samples(
    kind: Literal["all", "legit", "fraud"] = Query(default="all"),
    limit: int = Query(default=6, ge=1, le=25),
    seed: int | None = Query(default=None),
) -> list[TransactionSample]:
    engine = get_ml_engine()
    return engine.get_samples(kind=kind, limit=limit, seed=seed)


@router.post("/transactions/predict", response_model=MLPredictResponse)
def predict_transaction(
    body: MLPredictRequest,
    user: CurrentUser,
) -> MLPredictResponse:
    try:
        engine = get_ml_engine()
        pred = engine.predict(body.transaction, threshold=body.threshold)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"ML inference error: {exc}") from exc

    gemini_expl: str | None = None
    gemini_src: str | None = None
    if body.include_gemini_explanation:
        gemini = get_gemini_service()
        gemini_expl, gemini_src = gemini.explain_ml_prediction(
            fraud_probability=pred["fraud_probability"],
            risk_level=pred["risk_level"],
            threshold=body.threshold,
            top_contributions=[c.model_dump() for c in pred["top_contributions"]],
            language=body.language,
        )

    scan_id: str | None = None
    if body.save_to_history:
        store = get_store()
        profile = store.get_profile(user)
        if profile.get("save_scan_history", True):
            mapped_risk = "HIGH" if pred["risk_level"] == "high" else ("SUSPICIOUS" if pred["risk_level"] == "medium" else "LOW")
            saved = store.save_scan(
                user,
                {
                    "scan_type": "ml_transaction",
                    "risk_level": mapped_risk,
                    "category": "ULB Credit Card ML Risk Score",
                    "summary": f"ML fraud probability {pred['fraud_probability']*100:.1f}% at threshold {body.threshold:.2f}",
                    "analysis_source": "Live ML Prediction",
                    "language": body.language,
                    "explanation": gemini_expl or f"Model predicted {pred['fraud_probability']*100:.1f}% fraud probability on ULB PCA features.",
                    "redacted_input_preview": f"Amount=${body.transaction.Amount:.2f}, Time={body.transaction.Time:.0f}s (ULB PCA row)",
                    "warning_signs": [
                        {
                            "evidence": c.label,
                            "reason": "Increases ML fraud score" if c.direction == "increases_risk" else "Decreases ML fraud score",
                            "explanation": f"Linear contribution: {c.contribution:+.4f}",
                            "severity": "high" if c.direction == "increases_risk" else "low",
                        }
                        for c in pred["top_contributions"][:4]
                    ],
                    "recommended_actions": [
                        "Use threshold comparison in ML Lab to inspect false-positive trade-offs.",
                        "Remember: this model applies only to ULB dataset schema (V1-V28), not Indian UPI transactions.",
                    ],
                },
            )
            scan_id = saved["scan_id"]

    return MLPredictResponse(
        scan_id=scan_id,
        fraud_probability=pred["fraud_probability"],
        legit_probability=pred["legit_probability"],
        threshold=body.threshold,
        is_fraud=pred["is_fraud"],
        risk_level=pred["risk_level"],
        analysis_source="Live ML Prediction",
        top_contributions=pred["top_contributions"],
        model_limitations=MODEL_LIMITATIONS,
        gemini_explanation=gemini_expl,
        gemini_explanation_source=gemini_src,
    )
