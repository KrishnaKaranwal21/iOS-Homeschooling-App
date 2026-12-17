"""Starting hyperparameters and planner limits.

Values come from section 7 of the proposal and are starting points, to be tuned on validation data.
The planner limits must match the app's adaptive engine; change both together.
"""

from dataclasses import dataclass


@dataclass(frozen=True)
class GBDTConfig:
    """Two-headed gradient-boosted trees: completion classifier and pace regressor (scikit-learn)."""

    n_estimators: int = 200
    max_depth: int = 5  # proposal suggests 4–6
    learning_rate: float = 0.05
    subsample: float = 0.8
    min_samples_leaf: int = 40  # plays the role of XGBoost's min_child_weight on rows of this size


@dataclass(frozen=True)
class BanditConfig:
    """Thompson sampling over task types and lengths."""

    exploration_rate: float = 0.1  # decays as data grows
    prior_alpha: float = 1.0  # Beta(1, 1)
    prior_beta: float = 1.0


@dataclass(frozen=True)
class RevisionConfig:
    """Logistic switch from new learning to revision as the exam nears.

    w_revision = 1 / (1 + exp(k * (days_until_exam - t0)))
    """

    t0_days: float = 60.0
    k: float = 0.1
    max_revision_share: float = 0.7  # not in the proposal: a starting guess so the plan never becomes all revision


@dataclass(frozen=True)
class PlannerLimits:
    """Limits and sizing for any generated day. Mirrors the app's PlanningConfig.swift."""

    max_tasks_per_day: int = 5
    min_task_minutes: int = 15
    max_task_minutes: int = 60
    capacity_stretch: float = 1.1  # a day may ask a little more than the child usually finishes
    capacity_floor: float = 0.4  # a day never shrinks below this share of the hours per day
    short_task_below_completion: float = 0.5  # subjects finished less often than this get short tasks
    short_task_minutes: int = 30
    # How the family's quick "time it took" answer compares with the planned minutes.
    pace_ratio: tuple = (("less", 0.75), ("aboutRight", 1.0), ("more", 1.4))


@dataclass(frozen=True)
class DataConfig:
    """How old evidence fades."""

    half_life_days: float = 21.0  # about 3 weeks
    cold_start_weeks: int = 2  # use the rule-based planner until this much history exists
    min_resolved_tasks: int = 10  # ...and at least this many tasks with a known outcome
    recent_days: int = 7  # "recent completion" looks back this many days


GBDT = GBDTConfig()
BANDIT = BanditConfig()
REVISION = RevisionConfig()
LIMITS = PlannerLimits()
DATA = DataConfig()
