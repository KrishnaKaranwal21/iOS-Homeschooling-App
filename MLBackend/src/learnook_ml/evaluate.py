"""Compare the trained model with stage A (LearnerProfile alone) on children held out from training.

Stage A predicts completion with the subject's completion rate and time taken with planned minutes × the subject's
pace. Reports AUC, F1 (at 0.5) and log loss for completion, and mean absolute error in minutes for time taken,
overall and by how much history the child had. Also finds the best blend of the two per history band (on a 0.1
grid), which sets the weights in the app's `LearnerPredictor`.

Usage: python -m learnook_ml.evaluate [--rows data/rows.csv] [--model models/learner_outcomes.pkl]
"""

import argparse
import json
import pickle
from pathlib import Path

import numpy as np
from sklearn.metrics import f1_score, log_loss, roc_auc_score

from .features import FEATURE_NAMES
from .train import load_rows

#: History bands by resolved tasks.
BANDS = ((0, 10), (10, 40), (40, 100), (100, 10**9))


def completion_metrics(labels, probabilities) -> dict:
    clipped = np.clip(probabilities, 1e-6, 1 - 1e-6)
    return {"auc": float(roc_auc_score(labels, clipped)) if len(set(labels)) > 1 else float("nan"),
            "f1": float(f1_score(labels, clipped >= 0.5)),
            "logLoss": float(log_loss(labels, clipped, labels=[0, 1]))}


def evaluate(data: dict, model: dict) -> dict:
    held = data["holdout"]
    X = data["X"][held]
    completed = data["completed"][held]
    pace = data["pace"][held]
    column = {name: index for index, name in enumerate(FEATURE_NAMES)}
    planned = X[:, column["plannedMinutes"]]
    resolved = X[:, column["resolvedTasks"]]

    stage_a_p = X[:, column["subjectCompletion"]]
    model_p = model["completion"].predict_proba(X)[:, 1]
    stage_a_minutes = planned * X[:, column["subjectPace"]]
    model_minutes = planned * np.exp(model["pace"].predict(X))
    actual_minutes = planned * pace
    timed = ~np.isnan(pace)

    def report(mask) -> dict:
        timed_mask = mask & timed
        result = {"rows": int(mask.sum()), "timedRows": int(timed_mask.sum())}
        for name, p, minutes in (("stageA", stage_a_p, stage_a_minutes), ("model", model_p, model_minutes)):
            result[name] = completion_metrics(completed[mask], p[mask])
            result[name]["minutesMAE"] = float(np.mean(np.abs(minutes[timed_mask] - actual_minutes[timed_mask])))
        # Best blend weight for the model, on a 0.1 grid, by log loss.
        weights = np.linspace(0, 1, 11)
        losses = [completion_metrics(completed[mask], w * model_p[mask] + (1 - w) * stage_a_p[mask])["logLoss"]
                  for w in weights]
        result["bestCompletionWeight"] = float(weights[int(np.argmin(losses))])
        errors = [np.mean(np.abs(w * model_minutes[timed_mask] + (1 - w) * stage_a_minutes[timed_mask]
                                 - actual_minutes[timed_mask])) for w in weights]
        result["bestMinutesWeight"] = float(weights[int(np.argmin(errors))])
        return result

    everyone = np.ones(len(X), dtype=bool)
    bands = {f"{low}-{high if high < 10**9 else 'more'}": report((resolved >= low) & (resolved < high))
             for low, high in BANDS}
    return {"heldOutChildren": int(len(set(data["child"][held]))), "all": report(everyone), "byResolvedTasks": bands}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--rows", type=Path, default=Path("data/rows.csv"))
    parser.add_argument("--model", type=Path, default=Path("models/learner_outcomes.pkl"))
    parser.add_argument("--out", type=Path, default=Path("models/evaluation.json"))
    args = parser.parse_args()
    with args.model.open("rb") as file:
        model = pickle.load(file)
    result = evaluate(load_rows(args.rows), model)
    args.out.write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
