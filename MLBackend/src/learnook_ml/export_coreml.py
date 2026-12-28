"""Writes the trained model as the Core ML file the app uses, models/LearnerOutcomes.mlmodel.

- Inputs: the numbers in features.FEATURE_NAMES, in that order.
- `completionProbability`: the chance that the task gets finished, 0 to 1.
- `logPace`: log(time taken ÷ planned time). The app takes exp() of it and multiplies by the planned minutes.

The trees are copied node by node, because coremltools' own converter supports only old scikit-learn versions. Before
anything is written, Core ML and scikit-learn must predict the same on held-out rows.

The file is called LearnerOutcomes so that the class Xcode makes from it does not clash with the app's LearnerPredictor.

Usage: python -m learnook_ml.export_coreml [--model models/learner_outcomes.pkl] [--install]
  --install also copies the file into the app (Homeschool/Resources/).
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
MODEL_FILE = Path("models/LearnerOutcomes.mlmodel")
INPUTS = [(name, datatypes.Double()) for name in FEATURE_NAMES]


def tree_spec(model, output: str, is_probability: bool):
    """One part of the model as Core ML trees: a start value, plus learning rate × the leaf reached in every tree."""
    builder = TreeEnsembleRegressor(INPUTS, output)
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
    if is_probability:
        builder.set_post_evaluation_transform("Regression_Logistic")
    return builder.spec


def build(model: dict, version: str, notes: dict) -> ct.models.MLModel:
    """Both parts in one Core ML model. `notes` are kept in the file for whoever opens it in Xcode."""
    if tuple(model["features"]) != FEATURE_NAMES:
        raise SystemExit("The model was trained with other features than features.FEATURE_NAMES.")
    pipeline = Pipeline(INPUTS, [("completionProbability", datatypes.Double()), ("logPace", datatypes.Double())])
    pipeline.add_model(tree_spec(model["completion"], "completionProbability", is_probability=True))
    pipeline.add_model(tree_spec(model["pace"], "logPace", is_probability=False))

    mlmodel = ct.models.MLModel(pipeline.spec)
    mlmodel.author = "Learnook"
    mlmodel.version = version
    mlmodel.short_description = ("Chance a planned task is finished, and how long it takes compared with the plan. "
                                 "Trained offline on synthetic children (MLBackend/).")
    mlmodel.input_description["plannedMinutes"] = "Planned minutes of the task"
    mlmodel.output_description["completionProbability"] = "P(the task is finished), 0–1"
    mlmodel.output_description["logPace"] = "log(time taken ÷ planned time)"
    for key, value in notes.items():
        mlmodel.user_defined_metadata[key] = value
    return mlmodel


def notes_about(version: str, evaluation_file: Path) -> dict:
    notes = {"version": version, "features": ",".join(FEATURE_NAMES),
             "trainingData": "synthetic (learnook_ml.simulate)"}
    if evaluation_file.exists():
        result = json.loads(evaluation_file.read_text(encoding="utf-8"))["all"]
        model, stage_a = result["model"], result["stageA"]
        notes["heldOutAUC"] = f"{model['auc']:.3f} (stage A {stage_a['auc']:.3f})"
        notes["heldOutMinutesMAE"] = f"{model['minutesMAE']:.2f} (stage A {stage_a['minutesMAE']:.2f})"
    return notes


def largest_difference(mlmodel, model: dict, rows: np.ndarray) -> float:
    """How far apart Core ML and scikit-learn are at most, over all rows and both outputs."""
    chances = model["completion"].predict_proba(rows)[:, 1]
    paces = model["pace"].predict(rows)
    largest = 0.0
    for row, chance, pace in zip(rows, chances, paces):
        answer = mlmodel.predict({name: float(value) for name, value in zip(FEATURE_NAMES, row)})
        largest = max(largest, abs(answer["completionProbability"] - chance), abs(answer["logPace"] - pace))
    return largest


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
    mlmodel = build(model, args.version, notes_about(args.version, args.evaluation))

    data = load_rows(args.rows)
    difference = largest_difference(mlmodel, model, data["X"][data["holdout"]][:500])
    print(f"Largest Core ML vs scikit-learn difference on held-out rows: {difference:.2e}")
    if difference > 1e-6:
        raise SystemExit("Core ML predictions do not match the trained model; not exporting.")

    mlmodel.save(str(MODEL_FILE))
    print(f"Saved {MODEL_FILE} ({MODEL_FILE.stat().st_size // 1024} KB)")
    if args.install:
        shutil.copy(MODEL_FILE, APP_RESOURCES)
        print(f"Installed {APP_RESOURCES / MODEL_FILE.name}")


if __name__ == "__main__":
    main()
