"""Train the completion and duration model.

LightGBM with the starting values in config.GBDT: a classifier for P(complete) and a regressor for actual minutes.
Splits by child, not by row, so no child appears in both training and validation.

Placeholder until Phase 4 of Docs/AdaptivePlanner-HybridPlan.md.
"""


def main() -> None:
    raise NotImplementedError("Planned for Phase 4. See Docs/AdaptivePlanner-HybridPlan.md.")


if __name__ == "__main__":
    main()
