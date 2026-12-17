"""Train the completion and pace model.

Two heads of gradient-boosted trees (scikit-learn, values from config.GBDT):

- `completion`: a classifier for P(the task is finished);
- `pace`: a regressor for log(time taken ÷ planned time), on the rows where the family said how long it took.
  Predicting the ratio rather than minutes keeps the trees right for task lengths they saw less often.

Splits by child, not by row, so no child is in both training and validation. scikit-learn is used rather than
XGBoost or LightGBM because it needs no system libraries; `export_coreml.py` writes its trees to Core ML directly.

Usage: python -m learnook_ml.train [--rows data/rows.csv] [--out models/learner_outcomes.pkl]
"""

import argparse
import csv
import hashlib
import pickle
from pathlib import Path

import numpy as np
from sklearn.ensemble import GradientBoostingClassifier, GradientBoostingRegressor

from . import config
from .features import FEATURE_NAMES

#: Share of children held out for validation.
HOLDOUT = 0.2


def is_holdout(child_id: str) -> bool:
    """A stable split by child: the same child is always on the same side."""
    digest = hashlib.sha256(child_id.encode()).digest()
    return digest[0] / 256 < HOLDOUT


def load_rows(path: Path) -> dict:
    with path.open(encoding="utf-8") as file:
        rows = list(csv.DictReader(file))
    features = np.array([[float(row[name]) for name in FEATURE_NAMES] for row in rows])
    return {
        "X": features,
        "completed": np.array([int(row["completed"]) for row in rows]),
        "pace": np.array([float(row["pace"]) if row["pace"] else np.nan for row in rows]),
        "holdout": np.array([is_holdout(row["childID"]) for row in rows]),
        "child": np.array([row["childID"] for row in rows]),
    }


def fit(data: dict, seed: int = 0) -> dict:
    gbdt = config.GBDT
    train = ~data["holdout"]
    shared = dict(n_estimators=gbdt.n_estimators, max_depth=gbdt.max_depth, learning_rate=gbdt.learning_rate,
                  subsample=gbdt.subsample, min_samples_leaf=gbdt.min_samples_leaf, random_state=seed)
    completion = GradientBoostingClassifier(**shared)
    completion.fit(data["X"][train], data["completed"][train])
    timed = train & ~np.isnan(data["pace"])
    pace = GradientBoostingRegressor(loss="squared_error", **shared)
    pace.fit(data["X"][timed], np.log(data["pace"][timed]))
    return {"features": FEATURE_NAMES, "completion": completion, "pace": pace}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--rows", type=Path, default=Path("data/rows.csv"))
    parser.add_argument("--out", type=Path, default=Path("models/learner_outcomes.pkl"))
    args = parser.parse_args()
    data = load_rows(args.rows)
    print(f"{len(data['X'])} rows, {int((~data['holdout']).sum())} for training")
    model = fit(data)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("wb") as file:
        pickle.dump(model, file)
    print(f"Saved {args.out}")


if __name__ == "__main__":
    main()
