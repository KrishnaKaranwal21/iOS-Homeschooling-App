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
│   └── learning_event.schema.json   Draft contract for the app's learning event log (Phase 1)
├── src/learnook_ml/
│   ├── config.py          Starting hyperparameters and planner limits (proposal section 7)
│   ├── simulate.py        Synthetic children and weeks                          Phase 4
│   ├── features.py        Event log → training rows (same features as the app)  Phase 4
│   ├── train.py           LightGBM: P(complete) and predicted minutes           Phase 4
│   ├── export_coreml.py   Trained model → .mlmodel for the app                  Phase 4
│   └── evaluate.py        Replay: adaptive vs rule-based planner                 Phase 4–6
├── tests/                 Checks that run without the ML dependencies
├── data/                  Generated datasets (git-ignored)
└── models/                Trained and exported models (git-ignored)
```

Modules marked with a phase are placeholders. Each states what it will do and raises `NotImplementedError` until its
phase starts.

## How it connects to the app

| App side (Swift) | Backend side (Python) |
|---|---|
| `Services/Planning/PlanEngine.swift`: the protocol every planner implements | Nothing to mirror; engines live in the app |
| `Services/Planning/RuleBasedPlanEngine.swift`: today's planner, the baseline | `evaluate.py` compares against the same rules |
| `Services/Planning/PlanValidator.swift`: rules every plan must pass | `evaluate.py` applies the same rules to simulated plans |
| Learning event log (Phase 1, not built yet) | `schema/learning_event.schema.json` is the shared format |
| `LearnerPredictor` (Phase 2/4) loads the `.mlmodel` | `export_coreml.py` writes it, with input names fixed in `features.py` |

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
