"""Trains the completion and pace model.

It has two parts, both gradient-boosted trees from scikit-learn:

- `completion` predicts the chance that a task gets finished;
- `pace` predicts log(time taken ÷ planned time), learned from the rows where the family said how long the task took. A
  ratio rather than minutes keeps the trees right for task lengths they saw less often.

One child in five is held out to test the model on: whole children, not single rows, so no child is on both sides.
scikit-learn is used rather than XGBoost or LightGBM because it needs no system libraries; `export_coreml.py` writes its
trees to Core ML directly.

Usage: python -m learnook_ml.train [--rows data/rows.csv] [--out models/learner_outcomes.pkl]
"""

import argparse
import csv
import hashlib
import pickle
from pathlib import Path

import numpy as np
from sklearn.ensemble import GradientBoostingClassifier, GradientBoostingRegressor

from .features import FEATURE_NAMES

#: Share of children held out for testing.
HOLDOUT = 0.2

#: Starting values, to be tuned on real data.
TREE_SETTINGS = {"n_estimators": 200, "max_depth": 5, "learning_rate": 0.05, "subsample": 0.8, "min_samples_leaf": 40,
                 "random_state": 0}


def is_holdout(child_id: str) -> bool:
    """The same child is always on the same side."""
    digest = hashlib.sha256(child_id.encode()).digest()
    return digest[0] / 256 < HOLDOUT


def load_rows(path: Path) -> dict:
    """The rows as arrays: the features ("X"), the two answers, the child, and whether the child is held out."""
    with path.open(encoding="utf-8") as file:
        rows = list(csv.DictReader(file))
    return {
        "X": np.array([[float(row[name]) for name in FEATURE_NAMES] for row in rows]),
        "completed": np.array([int(row["completed"]) for row in rows]),
        "pace": np.array([float(row["pace"] or "nan") for row in rows]),
        "child": np.array([row["childID"] for row in rows]),
        "holdout": np.array([is_holdout(row["childID"]) for row in rows]),
    }


def fit(data: dict) -> dict:
    train = ~data["holdout"]
    completion = GradientBoostingClassifier(**TREE_SETTINGS)
    completion.fit(data["X"][train], data["completed"][train])
    timed = train & ~np.isnan(data["pace"])
    pace = GradientBoostingRegressor(**TREE_SETTINGS)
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
