"""Event log to training rows.

One row per planned task with the features the app's LearnerPredictor computes on the device (subject, weekday,
planned minutes, position in the day, recent completion rate, pace ratio, days until exam), plus the labels:
completed (bool) and actual minutes. Feature names and order are the Core ML model's input contract.

Placeholder until Phase 4 of Docs/AdaptivePlanner-HybridPlan.md.
"""


def main() -> None:
    raise NotImplementedError("Planned for Phase 4. See Docs/AdaptivePlanner-HybridPlan.md.")


if __name__ == "__main__":
    main()
