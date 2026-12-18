"""Independent holdout validation threshold evaluation for the preserved ML model."""

from __future__ import annotations

from collections.abc import Iterable
from functools import lru_cache

import numpy as np
from sklearn.metrics import (
    average_precision_score,
    confusion_matrix,
    f1_score,
    precision_recall_curve,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.model_selection import train_test_split

from app.ml_engine import get_ml_engine
from app.schemas import PRCurvePoint, ThresholdEvaluationReport, ThresholdMetricsRow

DEFAULT_THRESHOLDS = [0.10, 0.30, 0.50, 0.70, 0.85, 0.90, 0.95, 0.99]


def compute_threshold_row(
    y_true: np.ndarray, y_proba: np.ndarray, threshold: float
) -> ThresholdMetricsRow:
    y_pred = (y_proba >= threshold).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_true, y_pred, labels=[0, 1]).ravel()
    fpr = float(fp / (fp + tn)) if (fp + tn) > 0 else 0.0
    return ThresholdMetricsRow(
        threshold=round(float(threshold), 4),
        tp=int(tp),
        fp=int(fp),
        tn=int(tn),
        fn=int(fn),
        precision=round(float(precision_score(y_true, y_pred, zero_division=0)), 6),
        recall=round(float(recall_score(y_true, y_pred, zero_division=0)), 6),
        f1=round(float(f1_score(y_true, y_pred, zero_division=0)), 6),
        false_positive_rate=round(fpr, 6),
    )


def evaluate_thresholds_on_data(
    y_true: np.ndarray,
    y_proba: np.ndarray,
    thresholds: Iterable[float] = DEFAULT_THRESHOLDS,
    split_name: str = "Independent imbalanced holdout split",
) -> ThresholdEvaluationReport:
    roc_auc = round(float(roc_auc_score(y_true, y_proba)), 6)
    pr_auc = round(float(average_precision_score(y_true, y_proba)), 6)

    rows = [compute_threshold_row(y_true, y_proba, t) for t in thresholds]
    default_row = compute_threshold_row(y_true, y_proba, 0.50)

    precisions, recalls, pr_thresholds = precision_recall_curve(y_true, y_proba)
    step = max(1, len(pr_thresholds) // 35)
    pr_points: list[PRCurvePoint] = []
    for idx in range(0, len(pr_thresholds), step):
        pr_points.append(
            PRCurvePoint(
                recall=round(float(recalls[idx]), 4),
                precision=round(float(precisions[idx]), 4),
                threshold=round(float(pr_thresholds[idx]), 4),
            )
        )

    return ThresholdEvaluationReport(
        evaluation_split=split_name,
        total_rows=len(y_true),
        fraud_rows=int(np.sum(y_true == 1)),
        legit_rows=int(np.sum(y_true == 0)),
        roc_auc=roc_auc,
        pr_auc=pr_auc,
        default_threshold_metrics=default_row,
        threshold_comparison=rows,
        pr_curve=pr_points,
        notes=[
            "Evaluated exclusively on holdout rows excluded from the 80% balanced training split (preserving the real 0.17% prevalence).",
            "High ROC-AUC with low default-threshold precision occurs because random undersampling shifts the model prior to 50% while true fraud prevalence is ~0.035% in holdout.",
            "Raising the decision threshold substantially reduces false positives (FPR) and improves precision at the cost of lower fraud recall.",
        ],
    )


@lru_cache(maxsize=1)
def get_holdout_threshold_evaluation() -> ThresholdEvaluationReport:
    """Reproduce the exact non-training holdout split from ml-reference/train.py and score the saved model."""
    engine = get_ml_engine()
    from fraud_detection.data import split_xy  # type: ignore[import-not-found]
    from fraud_detection.train import undersample  # type: ignore[import-not-found]

    X, y = split_xy(engine.dataset)
    X_bal, y_bal = undersample(X, y, random_state=42)
    X_train, _, _, _ = train_test_split(
        X_bal, y_bal, test_size=0.2, random_state=42, stratify=y_bal
    )
    holdout_mask = ~X.index.isin(X_train.index)
    X_hold = X[holdout_mask]
    y_hold = y[holdout_mask].to_numpy()
    proba_hold = engine._predictor.predict_proba(X_hold).to_numpy()

    return evaluate_thresholds_on_data(
        y_true=y_hold,
        y_proba=proba_hold,
        split_name="ULB non-training holdout rows (284,020 txns, 98 frauds)",
    )
