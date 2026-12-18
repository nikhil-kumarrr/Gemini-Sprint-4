"""Pydantic v2 schemas for FraudShield AI REST API."""

from __future__ import annotations

from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, Field

RiskLevel = Literal["HIGH", "SUSPICIOUS", "LOW", "INCONCLUSIVE"]
AnalysisSource = Literal[
    "Live Gemini Analysis",
    "Live ML Prediction",
    "Local Rule-Based Analysis",
    "Offline Demonstration",
    "gemini",
]
LanguageCode = Literal["en", "hi"]
ScanType = Literal["message", "screenshot", "qr", "upi", "url", "ml_transaction"]

ADVISORY_DISCLAIMER = (
    "Advisory only: FraudShield AI never transfers money, executes payments, "
    "blocks bank accounts, or accesses private banking systems. Always verify "
    "through your bank or payment app's official channels."
)


class WarningSign(BaseModel):
    evidence: str = Field(..., min_length=1, max_length=500)
    reason: str = Field(..., min_length=1, max_length=300)
    explanation: str = Field(default="", max_length=800)
    severity: Literal["high", "medium", "low"] = "medium"


class ScanResult(BaseModel):
    scan_id: str | None = None
    scan_type: ScanType = "message"
    risk_level: RiskLevel
    category: str = Field(..., min_length=1, max_length=160)
    summary: str = Field(..., min_length=1, max_length=600)
    analysis_source: str
    warning_signs: list[WarningSign] = Field(default_factory=list)
    recommended_actions: list[str] = Field(default_factory=list)
    verification_checklist: list[str] = Field(default_factory=list)
    uncertainties: list[str] = Field(default_factory=list)
    language: LanguageCode = "en"
    explanation: str = ""
    hindi_explanation: str | None = None
    redacted_input_preview: str = ""
    extracted_details: dict[str, Any] = Field(default_factory=dict)
    created_at: datetime | None = None
    advisory_disclaimer: str = ADVISORY_DISCLAIMER


class GeminiScanPayload(BaseModel):
    """Strict schema validated directly against Gemini structured JSON output."""

    risk_level: RiskLevel
    category: str = Field(..., min_length=1, max_length=160)
    summary: str = Field(..., min_length=1, max_length=600)
    explanation: str = Field(default="", max_length=2000)
    hindi_explanation: str | None = Field(default=None, max_length=2000)
    warning_signs: list[WarningSign] = Field(default_factory=list)
    recommended_actions: list[str] = Field(default_factory=list)
    verification_checklist: list[str] = Field(default_factory=list)
    uncertainties: list[str] = Field(default_factory=list)
    language: LanguageCode = "en"


class MessageScanRequest(BaseModel):
    content: str = Field(..., min_length=3, max_length=8000)
    channel: str = Field(default="sms", max_length=40)
    language: LanguageCode = "en"
    save_to_history: bool = True
    demo_mode: bool = False


class QRScanRequest(BaseModel):
    payload: str = Field(..., min_length=2, max_length=4000)
    language: LanguageCode = "en"
    save_to_history: bool = True
    demo_mode: bool = False


class UPIScanRequest(BaseModel):
    upi_id: str = Field(default="", max_length=200)
    payee_name: str = Field(default="", max_length=200)
    amount: float | None = Field(default=None, ge=0.0, le=100_000_000.0)
    note: str = Field(default="", max_length=1000)
    request_type: Literal["collect", "pay", "unknown"] = "unknown"
    raw_text: str = Field(default="", max_length=4000)
    language: LanguageCode = "en"
    save_to_history: bool = True
    demo_mode: bool = False


class URLScanRequest(BaseModel):
    url: str = Field(..., min_length=3, max_length=2048)
    context: str = Field(default="", max_length=2000)
    language: LanguageCode = "en"
    save_to_history: bool = True
    demo_mode: bool = False


class CompareScansRequest(BaseModel):
    original_content: str = Field(..., min_length=3, max_length=8000)
    modified_content: str = Field(..., min_length=3, max_length=8000)
    language: LanguageCode = "en"


class CompareScansResponse(BaseModel):
    original: ScanResult
    modified: ScanResult
    added_warning_signs: list[WarningSign] = Field(default_factory=list)
    removed_warning_signs: list[WarningSign] = Field(default_factory=list)
    persisting_warning_signs: list[WarningSign] = Field(default_factory=list)
    risk_shift: str


class AssistantChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=4000)
    conversation_id: str | None = None
    scan_id: str | None = None
    scan_context: dict[str, Any] | None = None
    language: LanguageCode = "en"
    save_history: bool = True
    demo_mode: bool = False


class AssistantChatResponse(BaseModel):
    conversation_id: str
    reply: str
    language: LanguageCode
    analysis_source: str
    suggested_questions: list[str] = Field(default_factory=list)
    verified_resources: list[dict[str, str]] = Field(default_factory=list)
    advisory_disclaimer: str = ADVISORY_DISCLAIMER


class TransactionFeaturesInput(BaseModel):
    Time: float = Field(..., ge=0.0)
    Amount: float = Field(..., ge=0.0)
    V1: float
    V2: float
    V3: float
    V4: float
    V5: float
    V6: float
    V7: float
    V8: float
    V9: float
    V10: float
    V11: float
    V12: float
    V13: float
    V14: float
    V15: float
    V16: float
    V17: float
    V18: float
    V19: float
    V20: float
    V21: float
    V22: float
    V23: float
    V24: float
    V25: float
    V26: float
    V27: float
    V28: float


class TransactionSample(BaseModel):
    sample_id: str
    ground_truth_label: Literal["fraud", "legit"]
    hour_of_day: int
    features: TransactionFeaturesInput


class FeatureContribution(BaseModel):
    feature: str
    label: str
    contribution: float
    direction: Literal["increases_risk", "decreases_risk"]
    abs_impact: float


class MLPredictRequest(BaseModel):
    transaction: TransactionFeaturesInput
    threshold: float = Field(default=0.5, ge=0.0, le=1.0)
    include_gemini_explanation: bool = False
    language: LanguageCode = "en"
    save_to_history: bool = True


class MLPredictResponse(BaseModel):
    scan_id: str | None = None
    fraud_probability: float
    legit_probability: float
    threshold: float
    is_fraud: bool
    risk_level: Literal["low", "medium", "high"]
    analysis_source: str = "Live ML Prediction"
    top_contributions: list[FeatureContribution]
    model_limitations: list[str]
    gemini_explanation: str | None = None
    gemini_explanation_source: str | None = None
    advisory_disclaimer: str = ADVISORY_DISCLAIMER


class ThresholdMetricsRow(BaseModel):
    threshold: float
    tp: int
    fp: int
    tn: int
    fn: int
    precision: float
    recall: float
    f1: float
    false_positive_rate: float


class PRCurvePoint(BaseModel):
    recall: float
    precision: float
    threshold: float


class ThresholdEvaluationReport(BaseModel):
    evaluation_split: str
    total_rows: int
    fraud_rows: int
    legit_rows: int
    roc_auc: float
    pr_auc: float
    default_threshold_metrics: ThresholdMetricsRow
    threshold_comparison: list[ThresholdMetricsRow]
    pr_curve: list[PRCurvePoint]
    notes: list[str]


class ModelInfoResponse(BaseModel):
    model_name: str
    dataset_name: str
    dataset_transactions: int
    dataset_frauds: int
    dataset_prevalence_pct: float
    feature_count: int
    feature_columns: list[str]
    default_threshold: float
    limitations: list[str]
    threshold_evaluation: ThresholdEvaluationReport


class HistoryRecord(BaseModel):
    scan_id: str
    uid: str
    scan_type: ScanType
    risk_level: RiskLevel
    category: str
    summary: str
    analysis_source: str
    language: LanguageCode = "en"
    redacted_input_preview: str = ""
    result: dict[str, Any] = Field(default_factory=dict)
    created_at: datetime


class HistoryListResponse(BaseModel):
    items: list[HistoryRecord]
    total: int
    limit: int
    offset: int


class AnalyticsResponse(BaseModel):
    total_scans: int
    high_risk_count: int
    suspicious_count: int
    low_risk_count: int
    inconclusive_count: int
    weekly_activity: list[dict[str, Any]]
    monthly_activity: list[dict[str, Any]]
    risk_distribution: dict[str, int]
    category_breakdown: dict[str, int]
    top_warning_signs: list[dict[str, Any]]
    recommendations: list[str]


class ProfileResponse(BaseModel):
    uid: str
    email: str | None = None
    display_name: str = "FraudShield User"
    is_guest: bool = True
    preferred_language: LanguageCode = "en"
    theme_mode: Literal["system", "light", "dark"] = "light"
    data_retention_days: int = 30
    save_scan_history: bool = True
    save_conversations: bool = True
    biometric_lock_enabled: bool = False
    notifications_enabled: bool = True


class ProfileUpdateRequest(BaseModel):
    display_name: str | None = Field(default=None, min_length=1, max_length=100)
    preferred_language: LanguageCode | None = None
    theme_mode: Literal["system", "light", "dark"] | None = None
    data_retention_days: int | None = Field(default=None, ge=1, le=365)
    save_scan_history: bool | None = None
    save_conversations: bool | None = None
    biometric_lock_enabled: bool | None = None
    notifications_enabled: bool | None = None
