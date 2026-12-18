"""ML Transaction Lab wrapping the untouched ml-reference FraudPredictor and ULB dataset."""

from __future__ import annotations

import os
import sys
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd

from app.config import get_settings
from app.schemas import FeatureContribution, TransactionFeaturesInput, TransactionSample


def _ensure_ml_reference_on_path(ml_dir: Path) -> None:
    src_path = str((ml_dir / "src").resolve())
    if src_path not in sys.path:
        sys.path.insert(0, src_path)


class MLEngine:
    """Lazy loader for the preserved scikit-learn Logistic Regression pipeline and ULB dataset."""

    def __init__(self, ml_dir: Path | None = None) -> None:
        settings = get_settings()
        self.ml_dir = ml_dir or settings.resolved_ml_dir
        _ensure_ml_reference_on_path(self.ml_dir)
        from fraud_detection.predict import FraudPredictor  # type: ignore[import-not-found]

        self._predictor = FraudPredictor.from_dir(self.ml_dir / "models")
        self._df: pd.DataFrame | None = None
        self._rng = np.random.default_rng(42)

    @property
    def feature_columns(self) -> list[str]:
        return list(self._predictor.feature_columns)

    @property
    def dataset(self) -> pd.DataFrame:
        if self._df is None:
            from fraud_detection.data import load_data  # type: ignore[import-not-found]

            dataset_path = self.ml_dir / "data" / "creditcard.csv.gz"
            self._df = load_data(dataset_path)
        return self._df

    def get_samples(
        self, kind: str = "all", limit: int = 10, seed: int | None = None
    ) -> list[TransactionSample]:
        df = self.dataset
        if kind == "fraud":
            pool = df[df["Class"] == 1]
        elif kind == "legit":
            pool = df[df["Class"] == 0]
        else:
            pool = df

        n = max(1, min(limit, len(pool)))
        sampled = pool.sample(n=n, random_state=seed)
        samples: list[TransactionSample] = []
        for idx, row in sampled.iterrows():
            feat_dict = {col: float(row[col]) for col in ["Time", "Amount", *(f"V{i}" for i in range(1, 29))]}
            hour = int((float(row["Time"]) % 86400) // 3600)
            samples.append(
                TransactionSample(
                    sample_id=f"ulb-{idx}",
                    ground_truth_label="fraud" if int(row["Class"]) == 1 else "legit",
                    hour_of_day=hour,
                    features=TransactionFeaturesInput(**feat_dict),
                )
            )
        return samples

    def predict(
        self, transaction: TransactionFeaturesInput, threshold: float = 0.5
    ) -> dict[str, Any]:
        row_dict = transaction.model_dump()
        frame = pd.DataFrame([row_dict])
        scaled_df = self._predictor._features(frame)
        prob = float(self._predictor.model.predict_proba(scaled_df)[0, 1])

        if prob < 0.3:
            band = "low"
        elif prob < 0.7:
            band = "medium"
        else:
            band = "high"

        coefs = self._predictor.model.coef_[0]
        vals = scaled_df.iloc[0].values
        contributions: list[FeatureContribution] = []
        for feat_name, coef, val in zip(self.feature_columns, coefs, vals, strict=True):
            contrib = float(coef * val)
            if feat_name == "Amount":
                label = f"Transaction Amount (${transaction.Amount:,.2f})"
            elif feat_name == "Time":
                hour = int((transaction.Time % 86400) // 3600)
                label = f"Transaction Time (Hour {hour:02d}:00)"
            else:
                label = f"PCA Component {feat_name}"
            contributions.append(
                FeatureContribution(
                    feature=feat_name,
                    label=label,
                    contribution=round(contrib, 4),
                    direction="increases_risk" if contrib > 0 else "decreases_risk",
                    abs_impact=round(abs(contrib), 4),
                )
            )

        contributions.sort(key=lambda c: c.abs_impact, reverse=True)
        return {
            "fraud_probability": prob,
            "legit_probability": 1.0 - prob,
            "threshold": threshold,
            "is_fraud": prob >= threshold,
            "risk_level": band,
            "top_contributions": contributions[:6],
        }


_engine_instance: MLEngine | None = None


def get_ml_engine() -> MLEngine:
    global _engine_instance
    if _engine_instance is None:
        ml_dir = Path(os.environ.get("ML_REFERENCE_DIR", str(get_settings().resolved_ml_dir)))
        _engine_instance = MLEngine(ml_dir=ml_dir)
    return _engine_instance


MODEL_LIMITATIONS = [
    "Trained on the public ULB European credit card dataset (September 2013, 284,807 transactions, 492 frauds).",
    "Features V1-V28 are anonymised PCA components; this model cannot directly score Indian UPI transactions or SMS messages.",
    "Trained on a 984-row undersampled subset; at the default 0.50 threshold on imbalanced holdout data, recall is high (~89.8%) while precision is low (~0.96%) due to class imbalance (0.17% fraud).",
    "Advisory demonstration only: threshold tuning and human verification are mandatory in any production setting.",
]
