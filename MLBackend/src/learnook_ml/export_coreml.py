"""Export the trained model for the app.

Writes both heads into one Core ML pipeline, models/LearnerOutcomes.mlmodel:

- inputs: the Double features in features.FEATURE_NAMES, in that order;
- `completionProbability`: P(the task is finished), 0–1;
- `logPace`: log(time taken ÷ planned time); the app takes exp() and multiplies by the planned minutes.

The trees are copied node by node from scikit-learn into Core ML's tree ensemble format, so the export does not depend
on coremltools' scikit-learn converter (which supports only old scikit-learn versions). Before writing, predictions
from Core ML and scikit-learn are compared on held-out rows; the export stops if they differ.

The app file is named LearnerOutcomes so Xcode's generated class does not clash with the app's LearnerPredictor.

Usage: python -m learnook_ml.export_coreml [--model models/learner_outcomes.pkl] [--install]
  --install also copies the model to Homeschool/Resources/ in the app.
"""

import argparse
import json
import pickle
import shutil
from pathlib import Path

import numpy as np
import coremltools as ct
from coremltools.models import datatypes
from coremltools.models.pipeline import Pipeline
from coremltools.models.tree_ensemble import TreeEnsembleRegressor

from .features import FEATURE_NAMES
from .train import load_rows

APP_RESOURCES = Path(__file__).resolve().parents[3] / "Homeschool" / "Resources"
MODEL_NAME = "LearnerOutcomes"


def tree_spec(model, output: str, logistic: bool):
    """A gradient-boosted scikit-learn model as a Core ML tree ensemble: start value + learning rate × leaves."""
    inputs = [(name, datatypes.Double()) for name in FEATURE_NAMES]
    builder = TreeEnsembleRegressor(inputs, output)
    start = model._raw_predict_init(np.zeros((1, len(FEATURE_NAMES))))[0, 0]
    builder.set_default_prediction_value(float(start))
    for index, estimator in enumerate(model.estimators_[:, 0]):
        tree = estimator.tree_
        for node in range(tree.node_count):
            if tree.children_left[node] == -1:
                builder.add_leaf_node(index, node, float(model.learning_rate * tree.value[node, 0, 0]))
            else:
                builder.add_branch_node(index, node, int(tree.feature[node]), float(tree.threshold[node]),
                                        "BranchOnValueLessThanEqual", int(tree.children_left[node]),
                                        int(tree.children_right[node]))
    if logistic:
        builder.set_post_evaluation_transform("Regression_Logistic")
    return builder.spec


def build(model: dict, description: dict) -> ct.models.MLModel:
    if tuple(model["features"]) != FEATURE_NAMES:
        raise SystemExit("The model was trained with other features than features.FEATURE_NAMES.")
    pipeline = Pipeline([(name, datatypes.Double()) for name in FEATURE_NAMES],
                        [("completionProbability", datatypes.Double()), ("logPace", datatypes.Double())])
    pipeline.add_model(tree_spec(model["completion"], "completionProbability", logistic=True))
    pipeline.add_model(tree_spec(model["pace"], "logPace", logistic=False))
    mlmodel = ct.models.MLModel(pipeline.spec)
    mlmodel.author = "Learnook"
    mlmodel.short_description = ("Chance a planned task is finished, and how long it takes compared with the plan. "
                                 "Trained offline on synthetic children (MLBackend/).")
    mlmodel.version = description.get("version", "1")
    for key, value in description.items():
        mlmodel.user_defined_metadata[key] = str(value)
    mlmodel.input_description["plannedMinutes"] = "Planned minutes of the task"
    mlmodel.output_description["completionProbability"] = "P(the task is finished), 0–1"
    mlmodel.output_description["logPace"] = "log(time taken ÷ planned time)"
    return mlmodel


def check(mlmodel, model: dict, X: np.ndarray, count: int = 500) -> float:
    """Largest difference between Core ML and scikit-learn on `count` rows."""
    rows = X[:count]
    expected_p = model["completion"].predict_proba(rows)[:, 1]
    expected_pace = model["pace"].predict(rows)
    worst = 0.0
    for row, p, pace in zip(rows, expected_p, expected_pace):
        out = mlmodel.predict({name: float(value) for name, value in zip(FEATURE_NAMES, row)})
        worst = max(worst, abs(out["completionProbability"] - p), abs(out["logPace"] - pace))
    return worst


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--model", type=Path, default=Path("models/learner_outcomes.pkl"))
    parser.add_argument("--rows", type=Path, default=Path("data/rows.csv"))
    parser.add_argument("--evaluation", type=Path, default=Path("models/evaluation.json"))
    parser.add_argument("--version", default="1")
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    with args.model.open("rb") as file:
        model = pickle.load(file)

    description = {"version": args.version, "features": ",".join(FEATURE_NAMES),
                   "trainingData": "synthetic (learnook_ml.simulate)"}
    if args.evaluation.exists():
        summary = json.loads(args.evaluation.read_text(encoding="utf-8"))["all"]
        description["heldOutAUC"] = f"{summary['model']['auc']:.3f} (stage A {summary['stageA']['auc']:.3f})"
        description["heldOutMinutesMAE"] = (f"{summary['model']['minutesMAE']:.2f} "
                                            f"(stage A {summary['stageA']['minutesMAE']:.2f})")
    mlmodel = build(model, description)

    data = load_rows(args.rows)
    worst = check(mlmodel, model, data["X"][data["holdout"]])
    print(f"Largest Core ML vs scikit-learn difference on held-out rows: {worst:.2e}")
    if worst > 1e-6:
        raise SystemExit("Core ML predictions do not match the trained model; not exporting.")

    out = Path("models") / f"{MODEL_NAME}.mlmodel"
    mlmodel.save(str(out))
    print(f"Saved {out} ({out.stat().st_size // 1024} KB)")
    if args.install:
        shutil.copy(out, APP_RESOURCES / out.name)
        print(f"Installed {APP_RESOURCES / out.name}")


if __name__ == "__main__":
    main()
