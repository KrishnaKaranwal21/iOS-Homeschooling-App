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
    """Thompson sampling over task types and length buckets. Mirrors the bandit values in PlanningConfig.swift.

    Reward: 1 for a finished task, hard_reward when it felt hard, 0 when left undone. The app uses it to shorten a
    task by one bucket only when the shorter arm's draw beats the current one by shorten_margin, and to settle the
    odd revision slot near the exam.
    """

    prior_alpha: float = 1.0  # Beta(1, 1)
    prior_beta: float = 1.0
    length_bucket_minutes: int = 15  # arms at 15 / 30 / 45 / 60 minutes
    hard_reward: float = 0.5
    shorten_margin: float = 0.1


@dataclass(frozen=True)
class RevisionConfig:
    """Logistic switch from new learning to revision as the exam nears.

    w_revision = 1 / (1 + exp(k * (days_until_exam - t0)))
    """

    t0_days: float = 60.0
    k: float = 0.1
    max_revision_share: float = 0.7  # not in the proposal: a starting guess so the plan never becomes all revision
    interval_days: tuple = (2, 7, 21)  # after the first time, the second, then every time
    hard_interval_factor: float = 0.5  # topics marked hard come back sooner
    revision_max_minutes: int = 30
    spare_revision_min_completion: float = 0.75  # spare time gets revision only for children who finish their days
    spare_revision_minutes: int = 20


@dataclass(frozen=True)
class PlannerLimits:
    """Limits and sizing for any generated day. Mirrors the app's PlanningConfig.swift."""

    max_tasks_per_day: int = 5
    min_task_minutes: int = 15
    max_task_minutes: int = 60
    capacity_stretch: float = 1.4  # a day asks 40 % more than the child usually finishes (1.1 made days shrink)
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
