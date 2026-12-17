"""Python copy of the app's LearnerProfile (Homeschool/Models/Learning/LearnerProfile.swift).

It reads a child's learning events and estimates completion, pace, weekday capacity and hard subjects, with older
evidence fading. The Core ML model's inputs are built from these numbers, so this file must give the same values as
the Swift type; `HomeschoolTests/LearnerPredictorTests.swift` and `tests/test_features.py` check both against the
same fixture. Change both together.

Only the standard library is used, so the parity checks run without the ML dependencies.
"""

import math
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta

from . import config
from .syllabus import subject_key

DAY_NAMES = ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")
PACE_RATIO = dict(config.LIMITS.pace_ratio)


def parse_time(value: str) -> datetime:
    """RFC 3339 with an offset, as the app writes it."""
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def parse_day(value: str) -> date | None:
    try:
        return date.fromisoformat(value)
    except (TypeError, ValueError):
        return None


@dataclass
class SubjectStats:
    successes: float = 0.0
    failures: float = 0.0
    pace_log_sum: float = 0.0
    pace_weight: float = 0.0
    rated_weight: float = 0.0
    hard_weight: float = 0.0


@dataclass
class WeekdayStats:
    finished: float = 0.0
    planned: float = 0.0
    days: float = 0.0


@dataclass
class TaskState:
    subject: str
    topic_id: str | None
    scheduled_day: str
    minutes: int
    completed_at: datetime | None = None
    removed: bool = False
    withdrawn: bool = False
    time_taken: str | None = None
    difficulty: str | None = None
    missed_days: list = field(default_factory=list)


class TaskTracker:
    """Replays events into per-task state, in the same order and with the same rules as LearnerProfile.init.
    Feed events in time order with `apply`; take a `LearnerProfile` at any moment with `profile(now)`."""

    def __init__(self):
        self.tasks: dict[str, TaskState] = {}

    def apply(self, event: dict, tz) -> None:
        task_id = event["taskID"]
        kind = event["kind"]
        occurred = parse_time(event["occurredAt"])
        task = self.tasks.get(task_id)
        if task is None:
            day = event.get("scheduledDate")
            if day is None:
                return
            task = TaskState(subject=event.get("subject") or "", topic_id=event.get("topicID"), scheduled_day=day,
                             minutes=event.get("plannedMinutes") or 0)
            if kind == "completed":
                task.completed_at = occurred
            if kind == "removed":
                task.removed = True
            if kind == "withdrawn":
                task.withdrawn = True
            self.tasks[task_id] = task
            return

        if kind in ("planned", "restored"):
            day = event.get("scheduledDate")
            occurred_day = occurred.astimezone(tz).date().isoformat()
            if day is not None and day > task.scheduled_day and task.completed_at is None \
                    and task.scheduled_day < occurred_day:
                task.missed_days.append(task.scheduled_day)
            task.scheduled_day = day if day is not None else task.scheduled_day
            if event.get("plannedMinutes") is not None:
                task.minutes = event["plannedMinutes"]
            task.topic_id = event.get("topicID")
            task.withdrawn = False
            if kind == "restored":
                task.removed = False
        elif kind == "completed":
            task.completed_at = occurred
        elif kind == "uncompleted":
            task.completed_at = None
            task.time_taken = None
            task.difficulty = None
        elif kind == "removed":
            task.removed = True
        elif kind == "withdrawn":
            task.withdrawn = True
        elif kind == "moved":
            if event.get("toDate") is not None:
                task.scheduled_day = event["toDate"]
        elif kind == "minutesEdited":
            if event.get("newMinutes") is not None:
                task.minutes = event["newMinutes"]
        elif kind == "timeReported":
            task.time_taken = event.get("actualEstimate")
        elif kind == "rated":
            task.difficulty = event.get("rating")

    def profile(self, now: datetime) -> "LearnerProfile":
        return LearnerProfile(self.tasks.values(), now)


def sorted_events(events: list) -> list:
    """Time order; events at the same instant keep their order in the log (a stable sort, as in Swift)."""
    return sorted(events, key=lambda event: parse_time(event["occurredAt"]))


def profile_from_events(events: list, now: datetime) -> "LearnerProfile":
    """Same as `LearnerProfile(events:now:calendar:)` with a calendar in `now`'s time zone."""
    tracker = TaskTracker()
    for event in sorted_events(events):
        tracker.apply(event, now.tzinfo)
    return tracker.profile(now)


class LearnerProfile:
    def __init__(self, tasks, now: datetime):
        tz = now.tzinfo
        today = now.date()
        self.subjects: dict[str, SubjectStats] = {}
        self.weekdays: dict[str, WeekdayStats] = {}
        self.completion_hours: dict[int, float] = {}
        self.hard_topic_ids: set = set()
        self.resolved_tasks = 0
        self.history_days = 0
        recent = [0, 0]  # successes, failures in the last week

        def weight(day: str) -> float:
            parsed = parse_day(day)
            if parsed is None:
                return 0.0
            age = (today - parsed).days
            return 0.5 ** (max(0, age) / config.DATA.half_life_days)

        def stats(subject: str) -> SubjectStats:
            return self.subjects.setdefault(subject_key(subject), SubjectStats())

        def note_recent(day: str, success: bool) -> None:
            parsed = parse_day(day)
            if parsed is not None and 1 <= (today - parsed).days <= config.DATA.recent_days:
                recent[0 if success else 1] += 1

        by_date: dict[str, list] = {}
        earliest = None

        def note(day: str) -> None:
            nonlocal earliest
            if earliest is None or day < earliest:
                earliest = day

        for task in tasks:
            for missed in task.missed_days:
                stats(task.subject).failures += weight(missed)
                by_date.setdefault(missed, [0.0, 0.0])[0] += task.minutes
                self.resolved_tasks += 1
                note_recent(missed, False)
                note(missed)
            if task.withdrawn and task.completed_at is None:
                continue
            if task.completed_at is not None:
                w = weight(task.scheduled_day)
                subject = stats(task.subject)
                subject.successes += w
                if task.time_taken is not None:
                    subject.pace_log_sum += w * math.log(PACE_RATIO[task.time_taken])
                    subject.pace_weight += w
                if task.difficulty is not None:
                    subject.rated_weight += w
                    if task.difficulty == "hard":
                        subject.hard_weight += w
                totals = by_date.setdefault(task.scheduled_day, [0.0, 0.0])
                totals[0] += task.minutes
                totals[1] += task.minutes
                hour = task.completed_at.astimezone(tz).hour
                self.completion_hours[hour] = self.completion_hours.get(hour, 0.0) + w
                if task.difficulty == "hard" and task.topic_id is not None:
                    self.hard_topic_ids.add(task.topic_id)
                self.resolved_tasks += 1
                note_recent(task.scheduled_day, True)
                note(task.scheduled_day)
            elif task.removed or task.scheduled_day < today.isoformat():
                stats(task.subject).failures += weight(task.scheduled_day)
                by_date.setdefault(task.scheduled_day, [0.0, 0.0])[0] += task.minutes
                self.resolved_tasks += 1
                note_recent(task.scheduled_day, False)
                note(task.scheduled_day)

        for day, (planned, finished) in by_date.items():
            parsed = parse_day(day)
            if day >= today.isoformat() or parsed is None:
                continue
            name = DAY_NAMES[parsed.weekday()]
            w = weight(day)
            entry = self.weekdays.setdefault(name, WeekdayStats())
            entry.finished += w * finished
            entry.planned += w * planned
            entry.days += w

        if earliest is not None and parse_day(earliest) is not None:
            self.history_days = max(0, (today - parse_day(earliest)).days)
        self.recent_successes, self.recent_failures = recent

    # Estimates, named as in Swift.

    @property
    def has_enough_history(self) -> bool:
        return self.resolved_tasks >= config.DATA.min_resolved_tasks and \
            self.history_days >= config.DATA.cold_start_weeks * 7

    @property
    def overall_completion(self) -> float:
        successes = sum(s.successes for s in self.subjects.values())
        failures = sum(s.failures for s in self.subjects.values())
        return (1 + successes) / (2 + successes + failures)

    def completion_probability(self, subject: str) -> float:
        stats = self.subjects.get(subject_key(subject), SubjectStats())
        prior = 2.0
        return (prior * self.overall_completion + stats.successes) / (prior + stats.successes + stats.failures)

    def pace(self, subject: str) -> float:
        stats = self.subjects.get(subject_key(subject), SubjectStats())
        return math.exp(stats.pace_log_sum / (stats.pace_weight + 2))

    def capacity(self, day: str, hours_per_day: int) -> float:
        stats = self.weekdays.get(day, WeekdayStats())
        return (stats.finished + hours_per_day * 60) / (stats.days + 1)

    @property
    def preferred_hour(self) -> int | None:
        if not self.completion_hours:
            return None
        return min(self.completion_hours.items(), key=lambda item: (-item[1], item[0]))[0]

    @property
    def recent_completion(self) -> float:
        """Share of tasks finished over the last week, unweighted, with a uniform prior."""
        return (1 + self.recent_successes) / (2 + self.recent_successes + self.recent_failures)

    def weekday_finish_share(self, day: str) -> float:
        """Share of planned minutes finished on this weekday, starting from one fully finished hour."""
        stats = self.weekdays.get(day, WeekdayStats())
        return (stats.finished + 60) / (stats.planned + 60)

    def hard_share(self, subject: str) -> float:
        """Share of rated tasks in this subject marked hard, shrunk towards none."""
        stats = self.subjects.get(subject_key(subject), SubjectStats())
        return stats.hard_weight / (stats.rated_weight + 1)


def midnight(day: date, tz) -> datetime:
    return datetime(day.year, day.month, day.day, tzinfo=tz)


def add_days(day: date, count: int) -> date:
    return day + timedelta(days=count)
