# MLBackend

Offline machine-learning work for Learnook's adaptive planner. This is the "our model" half of the hybrid design in
[`Docs/AdaptivePlanner-HybridPlan.md`](../Docs/AdaptivePlanner-HybridPlan.md). The Foundation Model half (task
descriptions, parent notes) runs on the device and lives in the app, not here.

**Nothing here runs on a server or receives children's data.** This folder trains models on synthetic data and,
later, on pilot data that families opt in to share. The output is a Core ML model bundled into the app, where all
predictions run on the device.

## Layout

```
MLBackend/
├── schema/
│   └── learning_event.schema.json   Contract for the app's learning event log
├── src/learnook_ml/
│   ├── config.py           Hyperparameters and planner limits (mirrors PlanningConfig.swift)
│   ├── syllabus.py         Reads topic IDs from the app's NIOSSyllabus.json
│   ├── learner_profile.py  Python copy of the app's LearnerProfile (standard library only)
│   ├── simulate.py         Synthetic children and their weeks → data/sim/
│   ├── features.py         Event log → training rows (the Core ML input contract) → data/rows.csv
│   ├── train.py            Gradient-boosted trees: P(complete) and pace → models/learner_outcomes.pkl
│   ├── evaluate.py         Model vs stage A on held-out children → models/evaluation.json
│   ├── export_coreml.py    Both heads → models/LearnerOutcomes.mlmodel (and the app, with --install)
│   └── pilot.py            Pilot files from families → smart plan vs usual plan (section 9 measures)
├── tests/                  Checks that run without the ML dependencies, and the Swift/Python parity fixture
├── data/                   Generated datasets (git-ignored)
└── models/                 Trained and exported models (git-ignored; the app keeps its copy in Resources/)
```

## Training the model (Phase 4)

```bash
cd MLBackend
source .venv/bin/activate
export PYTHONPATH=src
python -m learnook_ml.simulate          # 1,500 children × 8 weeks
python -m learnook_ml.features          # about 270,000 rows
python -m learnook_ml.train             # about 1.5 minutes
python -m learnook_ml.evaluate
python -m learnook_ml.export_coreml --install
```

The export checks that Core ML and scikit-learn give the same predictions before it writes anything. If
`learner_profile.py` or `features.py` changes, run `python3 tests/make_learner_fixture.py` and make the Swift side
match: `LearnerPredictorTests` in the app reads the same fixture.

## Reading pilot files (Phase 6)

Families in the pilot send an anonymised file from Settings → Privacy → Learning pilot. Put the files in
`data/pilot/` (git-ignored: real children's data must never be committed) and run:

```bash
cd MLBackend
PYTHONPATH=src python3 -m learnook_ml.pilot data/pilot/*.json --json data/pilot-summary.json
```

It prints, by arm (smart plan vs usual plan), the share of planned minutes finished, carry-over rate, removals per
week, subject coverage, new topics per week and the share of children on track for their exam. Children with less
than 14 days in the pilot, or whose family turned Smart planning off, are listed but left out of the comparison. A
child sent in several files counts once, from the latest. With few children per arm the differences are not yet
reliable. The same files can later be used to retrain the outcome model (their events use the app's schema).

## How it connects to the app

| App side (Swift) | Backend side (Python) |
|---|---|
| `Services/Planning/PlanEngine.swift`: the protocol every planner implements | Nothing to mirror; engines live in the app |
| `Services/Planning/RuleBasedPlanEngine.swift`: today's planner, the baseline | `evaluate.py` compares against the same rules |
| `Services/Planning/PlanValidator.swift`: rules every plan must pass | `evaluate.py` applies the same rules to simulated plans |
| Learning event log (`LearningEventLog.swift`) | `schema/learning_event.schema.json` is the shared format |
| `LearnerFeatures` / `LearnerPredictor` load `LearnerOutcomes.mlmodel` | `export_coreml.py` writes it, with input names fixed in `features.py` |
| `LearnerProfile.swift` | `learner_profile.py`, checked against the same fixture on both sides |
| `Services/Pilot/PilotExport.swift`: the file a pilot family sends | `pilot.py` reads it (format `learnook-pilot`, version 1) |

Feature names and their order must match on both sides. When one side changes, change the other in the same commit.

## Setup

Python 3.11 or later.

```bash
cd MLBackend
python3 -m venv .venv
source .venv/bin/activate
pip install -e ".[dev]"
```

Run the checks (they also run without the install, using only the standard library):

```bash
python3 -m unittest discover -s tests
```

## Rules for this folder

- Only synthetic data, or pilot data that families opted in to share, ever lands in `data/`. It is git-ignored and
  must not be committed.
- Topic and chapter IDs come from the app's `Homeschool/Resources/NIOSSyllabus.json`. Never invent them.
- A model is only shipped if it beats the rule-based planner on the metrics in section 9 of the plan.
