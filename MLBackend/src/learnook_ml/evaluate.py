"""Compares the trained model with the child's own record on children held out from training.

The child's own record ("stage A", LearnerProfile alone) predicts the chance to finish a task with the subject's
completion rate, and the time with the planned minutes × the subject's pace. The report has AUC, F1 (at 0.5) and log
loss for finishing and the mean error in minutes for the time, overall and by how much history the child had.

It also finds the best mix of the two, in steps of 0.1. That sets the weights in the app's `LearnerPredictor`.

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

#: How much history the child had: tasks with a known outcome, from the first number up to the second.
HISTORY = {"0-10": (0, 10), "10-40": (10, 40), "40-100": (40, 100), "100-more": (100, np.inf)}


def completion_metrics(completed, chances) -> dict:
    chances = np.clip(chances, 1e-6, 1 - 1e-6)
    both_outcomes = len(set(completed)) > 1
    return {"auc": float(roc_auc_score(completed, chances)) if both_outcomes else float("nan"),
            "f1": float(f1_score(completed, chances >= 0.5)),
            "logLoss": float(log_loss(completed, chances, labels=[0, 1]))}


def best_weight(error) -> float:
    """The weight of the model, in steps of 0.1, with the smallest `error(weight)`."""
    weights = np.linspace(0, 1, 11)
    return float(weights[np.argmin([error(weight) for weight in weights])])


def evaluate(data: dict, model: dict) -> dict:
    held_out = data["holdout"]
    X, completed = data["X"][held_out], data["completed"][held_out]
    column = dict(zip(FEATURE_NAMES, X.T))
    planned = column["plannedMinutes"]
    actual_minutes = planned * data["pace"][held_out]
    timed = ~np.isnan(actual_minutes)

    # What each of the two predicts for every row.
    chances = {"stageA": column["subjectCompletion"], "model": model["completion"].predict_proba(X)[:, 1]}
    minutes = {"stageA": planned * column["subjectPace"], "model": planned * np.exp(model["pace"].predict(X))}

    def report(rows) -> dict:
        timed_rows = rows & timed

        def log_loss_of_mix(weight) -> float:
            mix = weight * chances["model"][rows] + (1 - weight) * chances["stageA"][rows]
            return completion_metrics(completed[rows], mix)["logLoss"]

        def minutes_error(predicted) -> float:
            return float(np.mean(np.abs(predicted - actual_minutes[timed_rows])))

        def minutes_error_of_mix(weight) -> float:
            return minutes_error(weight * minutes["model"][timed_rows] + (1 - weight) * minutes["stageA"][timed_rows])

        result = {"rows": int(rows.sum()), "timedRows": int(timed_rows.sum())}
        for name in ("stageA", "model"):
            result[name] = completion_metrics(completed[rows], chances[name][rows])
            result[name]["minutesMAE"] = minutes_error(minutes[name][timed_rows])
        result["bestCompletionWeight"] = best_weight(log_loss_of_mix)
        result["bestMinutesWeight"] = best_weight(minutes_error_of_mix)
        return result

    resolved = column["resolvedTasks"]
    return {"heldOutChildren": len(set(data["child"][held_out])),
            "all": report(np.ones(len(X), dtype=bool)),
            "byResolvedTasks": {name: report((resolved >= low) & (resolved < high))
                                for name, (low, high) in HISTORY.items()}}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--rows", type=Path, default=Path("data/rows.csv"))
    parser.add_argument("--model", type=Path, default=Path("models/learner_outcomes.pkl"))
    parser.add_argument("--out", type=Path, default=Path("models/evaluation.json"))
    args = parser.parse_args()
    with args.model.open("rb") as file:
        model = pickle.load(file)
    report = json.dumps(evaluate(load_rows(args.rows), model), indent=2)
    args.out.write_text(report, encoding="utf-8")
    print(report)


if __name__ == "__main__":
    main()
