"""Python copy of the app's LearnerProfile (Homeschool/Models/Learning/LearnerProfile.swift).

What the planner has learned about one child, read from their learning events: how often tasks get finished, how long
they take, how much gets done on each weekday and which subjects feel hard. Older evidence counts less.

The inputs of the Core ML model are built from these numbers, so this file must give the same values as the Swift type.
`HomeschoolTests/LearnerPredictorTests.swift` and `tests/test_features.py` check both against the same fixture. Change
both together. Only what those inputs need is copied, and only the standard library is used, so the check also runs
without the ML packages.
"""

import math
from dataclasses import dataclass, field
from datetime import date, datetime

from . import config
from .syllabus import subject_key

DAY_NAMES = ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")


def parse_time(event: dict) -> datetime:
    """When an event happened. The app writes the time zone too: "2027-01-04T09:00:00+05:30"."""
    return datetime.fromisoformat(event["occurredAt"])


def parse_day(text: str) -> date | None:
    """A day as the log writes it ("2027-01-04"), or None when it is unreadable."""
    try:
        return date.fromisoformat(text)
    except ValueError:
        return None


def in_time_order(events: list) -> list:
    """Events at the same moment keep the order they were logged in."""
    return sorted(events, key=parse_time)


def known(value, fallback):
    """`value`, or `fallback` when the event says nothing about it."""
    return fallback if value is None else value


# --- One task's history ---


@dataclass
class TaskHistory:
    """Where one task stands after its events so far."""

    subject: str
    topic_id: str | None
    scheduled_day: str
    minutes: int
    help_minutes: int = 0
    #: "new", "revision" or "practice".
    task_type: str = "new"
    completed_at: datetime | None = None
    #: The family took it off the day.
    is_removed: bool = False
    #: The planner dropped it, which says nothing about the child.
    is_withdrawn: bool = False
    #: The family's answers after a finished task.
    time_taken: str | None = None
    difficulty: str | None = None
    #: Days the planner moved the task away from after they had passed undone.
    missed_days: list = field(default_factory=list)

    @classmethod
    def from_first_event(cls, event: dict) -> "TaskHistory":
        kind = event["kind"]
        return cls(subject=event.get("subject") or "", topic_id=event.get("topicID"),
                   scheduled_day=event["scheduledDate"], minutes=event.get("plannedMinutes") or 0,
                   help_minutes=event.get("helpMinutes") or 0, task_type=event.get("taskType") or "new",
                   completed_at=parse_time(event) if kind == "completed" else None,
                   is_removed=kind == "removed", is_withdrawn=kind == "withdrawn")

    def apply(self, event: dict, time_zone) -> None:
        match event["kind"]:
            case "planned":
                self.replan(event, time_zone)
            case "restored":
                self.replan(event, time_zone)
                self.is_removed = False
            case "completed":
                self.completed_at = parse_time(event)
            case "uncompleted":
                self.completed_at = self.time_taken = self.difficulty = None
            case "removed":
                self.is_removed = True
            case "withdrawn":
                self.is_withdrawn = True
            case "moved":
                self.scheduled_day = known(event.get("toDate"), self.scheduled_day)
            case "minutesEdited":
                self.minutes = known(event.get("newMinutes"), self.minutes)
            case "timeReported":
                self.time_taken = event.get("actualEstimate")
            case "rated":
                self.difficulty = event.get("rating")

    def replan(self, event: dict, time_zone) -> None:
        """Takes the latest day, length and topic from a new plan."""
        new_day = known(event.get("scheduledDate"), self.scheduled_day)
        planned_on = parse_time(event).astimezone(time_zone).date().isoformat()
        # Moved to a later day after its own day had passed: the child missed it.
        if self.completed_at is None and self.scheduled_day < new_day and self.scheduled_day < planned_on:
            self.missed_days.append(self.scheduled_day)
        self.scheduled_day = new_day
        self.minutes = known(event.get("plannedMinutes"), self.minutes)
        self.help_minutes = known(event.get("helpMinutes"), self.help_minutes)
        self.topic_id = event.get("topicID")
        self.task_type = known(event.get("taskType"), self.task_type)
        self.is_withdrawn = False

    def has_outcome(self, today: str) -> bool:
        """Whether it is known how the task ended. A pending task whose day has not passed has no ending yet."""
        if self.completed_at is not None:
            return True
        return not self.is_withdrawn and (self.is_removed or self.scheduled_day < today)


class TaskTracker:
    """Replays learning events, which must come in time order. A profile can be taken at any moment in between."""

    def __init__(self):
        self.tasks: dict[str, TaskHistory] = {}

    def apply(self, event: dict, time_zone) -> None:
        task = self.tasks.get(event["taskID"])
        if task is not None:
            task.apply(event, time_zone)
        elif event.get("scheduledDate") is not None:
            self.tasks[event["taskID"]] = TaskHistory.from_first_event(event)

    def profile(self, now: datetime) -> "LearnerProfile":
        return LearnerProfile(self.tasks.values(), now)


# --- The profile ---


@dataclass
class SubjectStats:
    """Weighted outcomes for one subject."""

    successes: float = 0.0
    failures: float = 0.0
    #: Weighted sum of log(time taken ÷ planned time) and its weight.
    pace_log_sum: float = 0.0
    pace_weight: float = 0.0
    #: Weighted finished tasks the family rated, and those rated hard.
    rated_weight: float = 0.0
    hard_weight: float = 0.0


@dataclass
class PlannedMinutes:
    """Minutes planned and finished on one date, or weighted on one weekday."""

    planned: float = 0.0
    finished: float = 0.0


def weight_after(age: int | None) -> float:
    """How much an outcome counts: 1 today, half as much after every config.HALF_LIFE_DAYS, and nothing when its day is
    unreadable."""
    return 0.0 if age is None else 0.5 ** (max(0, age) / config.HALF_LIFE_DAYS)


class LearnerProfile:
    def __init__(self, tasks, now: datetime):
        self.subjects: dict[str, SubjectStats] = {}
        self.weekdays: dict[str, PlannedMinutes] = {}
        self.completion_hours: dict[int, float] = {}
        #: Topics the family marked hard.
        self.hard_topic_ids: set = set()
        #: Tasks with a known outcome: completed, removed, or left undone after their day.
        self.resolved_tasks = 0
        #: Days from the first known outcome to today.
        self.history_days = 0
        #: Unweighted outcomes of the last config.RECENT_DAYS days.
        self.recent_successes = 0
        self.recent_failures = 0

        self._today = now.date()
        self._minutes_by_day: dict[str, PlannedMinutes] = {}
        today = self._today.isoformat()
        for task in tasks:
            for day in task.missed_days:
                self._add_outcome(task, day, finished=False)
            if task.has_outcome(today):
                self._add_outcome(task, task.scheduled_day, finished=task.completed_at is not None)
            if task.completed_at is not None:
                self._add_completion(task, now.tzinfo)
        self._add_weekdays()

        first_day = parse_day(min(self._minutes_by_day, default=""))
        if first_day is not None:
            self.history_days = max(0, (self._today - first_day).days)

    def _add_outcome(self, task: TaskHistory, day: str, finished: bool) -> None:
        age = self._age(day)
        weight = weight_after(age)
        subject = self.subjects.setdefault(subject_key(task.subject), SubjectStats())
        minutes = self._minutes_by_day.setdefault(day, PlannedMinutes())
        minutes.planned += task.minutes
        if finished:
            minutes.finished += task.minutes
            subject.successes += weight
            if task.time_taken is not None:
                subject.pace_log_sum += weight * math.log(config.PACE_RATIO[task.time_taken])
                subject.pace_weight += weight
            if task.difficulty is not None:
                subject.rated_weight += weight
            if task.difficulty == "hard":
                subject.hard_weight += weight
        else:
            subject.failures += weight

        self.resolved_tasks += 1
        if age is not None and 1 <= age <= config.RECENT_DAYS:
            if finished:
                self.recent_successes += 1
            else:
                self.recent_failures += 1

    def _add_completion(self, task: TaskHistory, time_zone) -> None:
        """What only a finished task shows: the hour it was finished and whether its topic was hard."""
        hour = task.completed_at.astimezone(time_zone).hour
        weight = weight_after(self._age(task.scheduled_day))
        self.completion_hours[hour] = self.completion_hours.get(hour, 0.0) + weight
        if task.difficulty == "hard" and task.topic_id is not None:
            self.hard_topic_ids.add(task.topic_id)

    def _add_weekdays(self) -> None:
        """Today is still going on, so only earlier days say what the child manages on a weekday."""
        for day, minutes in self._minutes_by_day.items():
            age = self._age(day)
            if age is None or age <= 0:
                continue
            weight = weight_after(age)
            weekday = self.weekdays.setdefault(DAY_NAMES[parse_day(day).weekday()], PlannedMinutes())
            weekday.finished += weight * minutes.finished
            weekday.planned += weight * minutes.planned

    def _age(self, day: str) -> int | None:
        """How many days ago a day in the log was, or None when it is unreadable."""
        parsed = parse_day(day)
        return None if parsed is None else (self._today - parsed).days

    # Estimates, named as in Swift. Each starts from a neutral value and moves with evidence.

    @property
    def has_enough_history(self) -> bool:
        """Before this, the planner keeps to the rule-based plan."""
        return self.resolved_tasks >= config.MIN_RESOLVED_TASKS and self.history_days >= config.MIN_HISTORY_DAYS

    @property
    def overall_completion(self) -> float:
        """Share of tasks finished across all subjects, starting from one half."""
        successes = sum(stats.successes for stats in self.subjects.values())
        failures = sum(stats.failures for stats in self.subjects.values())
        return (1 + successes) / (2 + successes + failures)

    @property
    def recent_completion(self) -> float:
        """Share of tasks finished lately, unweighted."""
        return (1 + self.recent_successes) / (2 + self.recent_successes + self.recent_failures)

    def completion_probability(self, subject: str) -> float:
        """Chance the child finishes a task in this subject. With little evidence it stays near their overall rate."""
        stats = self._stats(subject)
        starting_weight = 2.0
        return (starting_weight * self.overall_completion + stats.successes) \
            / (starting_weight + stats.successes + stats.failures)

    def pace(self, subject: str) -> float:
        """How long tasks in this subject really take compared with the plan (1 = as planned)."""
        stats = self._stats(subject)
        return math.exp(stats.pace_log_sum / (stats.pace_weight + 2))

    def hard_share(self, subject: str) -> float:
        """Share of rated tasks in this subject the family marked hard, starting from none."""
        stats = self._stats(subject)
        return stats.hard_weight / (stats.rated_weight + 1)

    def weekday_finish_share(self, day: str) -> float:
        """Share of planned minutes finished on this weekday ("Mon"), starting from one fully finished hour."""
        minutes = self.weekdays.get(day, PlannedMinutes())
        return (minutes.finished + 60) / (minutes.planned + 60)

    @property
    def preferred_hour(self) -> int | None:
        """The hour of day the child most often finishes tasks; the earlier one when two are equal."""
        return min(self.completion_hours, key=lambda hour: (-self.completion_hours[hour], hour), default=None)

    def _stats(self, subject: str) -> SubjectStats:
        return self.subjects.get(subject_key(subject), SubjectStats())


def profile_from_events(events: list, now: datetime) -> LearnerProfile:
    """What a child's whole log says at the moment `now`, whose time zone decides where days begin."""
    tracker = TaskTracker()
    for event in in_time_order(events):
        tracker.apply(event, now.tzinfo)
    return tracker.profile(now)
