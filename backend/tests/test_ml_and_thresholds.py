"""Tests for ML Transaction Lab integration and independent holdout threshold evaluation."""

from __future__ import annotations

import numpy as np
from fastapi.testclient import TestClient

from app.main import app
from app.threshold_eval import compute_threshold_row, evaluate_thresholds_on_data


def test_threshold_evaluation_metrics_are_consistent():
    y_true = np.array([0, 0, 0, 0, 0, 1, 1, 1, 0, 0])
    y_proba = np.array([0.05, 0.12, 0.25, 0.55, 0.62, 0.45, 0.80, 0.95, 0.10, 0.20])

    row_low = compute_threshold_row(y_true, y_proba, 0.40)
    row_high = compute_threshold_row(y_true, y_proba, 0.75)

    assert row_low.tp + row_low.fn == 3
    assert row_low.fp + row_low.tn == 7
    assert row_high.fp <= row_low.fp
    assert row_high.precision >= row_low.precision

    report = evaluate_thresholds_on_data(y_true, y_proba, thresholds=[0.3, 0.5, 0.8])
    assert 0.0 <= report.roc_auc <= 1.0
    assert 0.0 <= report.pr_auc <= 1.0
    assert len(report.threshold_comparison) == 3
    assert len(report.pr_curve) >= 1


def test_ml_endpoints_with_preserved_model():
    client = TestClient(app)
    info = client.get("/api/v1/model/info")
    assert info.status_code == 200
    data = info.json()
    assert data["dataset_transactions"] == 284807
    assert data["dataset_frauds"] == 492
    assert data["feature_count"] == 30
    eval_rep = data["threshold_evaluation"]
    assert eval_rep["roc_auc"] > 0.95
    assert eval_rep["default_threshold_metrics"]["precision"] < 0.05  # honest low precision on imbalanced holdout

    samples = client.get("/api/v1/transactions/samples?kind=fraud&limit=2&seed=42")
    assert samples.status_code == 200
    sample_list = samples.json()
    assert len(sample_list) == 2
    assert sample_list[0]["ground_truth_label"] == "fraud"

    pred_resp = client.post(
        "/api/v1/transactions/predict",
        headers={"X-Guest-Id": "test-ml-user"},
        json={
            "transaction": sample_list[0]["features"],
            "threshold": 0.5,
            "include_gemini_explanation": True,
            "save_to_history": False,
        },
    )
    assert pred_resp.status_code == 200
    pred = pred_resp.json()
    assert 0.0 <= pred["fraud_probability"] <= 1.0
    assert pred["analysis_source"] == "Live ML Prediction"
    assert len(pred["top_contributions"]) == 6
    assert pred["gemini_explanation"]
