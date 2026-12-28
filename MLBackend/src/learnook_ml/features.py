"""Turns a learning event log into training rows.

There is one row for every planned task whose outcome is known. Its features are what the app knows on the morning of
the task's day: the learner profile from every event before that midnight (`learner_profile.py`), plus the task and its
day. The answers to learn are `completed` (1 or 0) and, when the family said how long the task took, `pace` (time taken
÷ planned time).

FEATURE_NAMES and their order are the contract with the app, which builds the same inputs in
`Homeschool/Services/Planning/LearnerFeatures.swift`. Change both together.

Usage: python -m learnook_ml.features [--data data/sim] [--out data/rows.csv]
"""

import argparse
import csv
import json
from datetime import date, datetime, timezone
from pathlib import Path

from .config import PACE_RATIO
from .learner_profile import DAY_NAMES, LearnerProfile, TaskHistory, TaskTracker, in_time_order, parse_day, parse_time

FEATURE_NAMES = (
    "plannedMinutes",       # the task's planned minutes
    "helpMinutes",          # parent help planned for it
    "weekday",              # 0 = Monday … 6 = Sunday
    "dayTasks",             # tasks planned that day, this one included
    "dayMinutes",           # minutes planned that day
    "subjectCompletion",    # LearnerProfile.completionProbability(subject:)
    "overallCompletion",    # LearnerProfile.overallCompletion
    "recentCompletion",     # LearnerProfile.recentCompletion (last 7 days)
    "subjectPace",          # LearnerProfile.pace(subject:)
    "weekdayFinishShare",   # LearnerProfile.weekdayFinishShare(on:)
    "subjectHardShare",     # LearnerProfile.hardShare(subject:)
    "resolvedTasks",        # LearnerProfile.resolvedTasks
    "daysUntilExam",        # days to the exam date, NO_EXAM_DAYS when there is none
    "isRevision",           # 1 for a revision of a finished topic, else 0
)

#: Stands for "no exam date" and caps far-away dates.
NO_EXAM_DAYS = 365


def task_features(profile: LearnerProfile, subject: str, day: date, planned_minutes: int, help_minutes: int,
                  day_tasks: int, day_minutes: int, exam_date: str | None, is_revision: bool = False) -> list:
    """The model's inputs for one task, in the order of FEATURE_NAMES."""
    weekday = day.weekday()
    return [
        float(planned_minutes),
        float(help_minutes),
        float(weekday),
        float(day_tasks),
        float(day_minutes),
        profile.completion_probability(subject),
        profile.overall_completion,
        profile.recent_completion,
        profile.pace(subject),
        profile.weekday_finish_share(DAY_NAMES[weekday]),
        profile.hard_share(subject),
        float(profile.resolved_tasks),
        float(days_until_exam(exam_date, day)),
        float(is_revision),
    ]


def days_until_exam(exam_date: str | None, day: date) -> int:
    exam = parse_day(exam_date or "")
    if exam is None:
        return NO_EXAM_DAYS
    return min(NO_EXAM_DAYS, max(0, (exam - day).days))


def time_zone(offset: str) -> timezone:
    """The time zone for an offset like "+05:30"."""
    return datetime.strptime(offset, "%z").tzinfo


def rows_from_log(events: list, child: dict) -> list:
    """Training rows for one child. `child` has an `id`, a `timeZone` ("+05:30") and maybe an `examDate`."""
    zone = time_zone(child.get("timeZone", "+05:30"))
    events = in_time_order(events)
    tracker = TaskTracker()
    replayed = 0
    rows = []
    for day, tasks in tasks_by_day(events, zone):
        # Everything that happened before this day, and nothing later.
        morning = datetime(day.year, day.month, day.day, tzinfo=zone)
        while replayed < len(events) and parse_time(events[replayed]) < morning:
            tracker.apply(events[replayed], zone)
            replayed += 1
        profile = tracker.profile(morning)
        day_minutes = sum(task.minutes for task in tasks.values())
        for task_id, task in sorted(tasks.items()):
            features = task_features(profile, task.subject, day, task.minutes, task.help_minutes,
                                     len(tasks), day_minutes, child.get("examDate"), task.task_type == "revision")
            has_pace = task.completed_at is not None and task.time_taken is not None
            rows.append({"childID": child["id"], "taskID": task_id, "day": day.isoformat(),
                         **dict(zip(FEATURE_NAMES, features)),
                         "completed": int(task.completed_at is not None),
                         "pace": PACE_RATIO[task.time_taken] if has_pace else ""})
    return rows


def tasks_by_day(events: list, zone: timezone) -> list[tuple[date, dict[str, TaskHistory]]]:
    """Every task whose outcome is known at the end of the log, by the day it was planned for, oldest day first."""
    if not events:
        return []
    tracker = TaskTracker()
    for event in events:
        tracker.apply(event, zone)
    last_day = parse_time(events[-1]).astimezone(zone).date().isoformat()

    days: dict[str, dict[str, TaskHistory]] = {}
    for task_id, task in tracker.tasks.items():
        if task.has_outcome(last_day):
            days.setdefault(task.scheduled_day, {})[task_id] = task
    return [(parse_day(text), days[text]) for text in sorted(days) if parse_day(text) is not None]


def load_simulation(folder: Path) -> tuple[list, dict]:
    """The children, and the events of each child by the child's ID."""
    children = json.loads((folder / "children.json").read_text(encoding="utf-8"))
    events: dict[str, list] = {child["id"]: [] for child in children}
    with (folder / "events.jsonl").open(encoding="utf-8") as lines:
        for line in lines:
            event = json.loads(line)
            events[event["childID"]].append(event)
    return children, events


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--data", type=Path, default=Path("data/sim"))
    parser.add_argument("--out", type=Path, default=Path("data/rows.csv"))
    args = parser.parse_args()
    children, events = load_simulation(args.data)
    count = 0
    with args.out.open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=["childID", "taskID", "day", *FEATURE_NAMES, "completed", "pace"])
        writer.writeheader()
        for child in children:
            rows = rows_from_log(events[child["id"]], child)
            writer.writerows(rows)
            count += len(rows)
    print(f"{count} rows from {len(children)} children → {args.out}")


if __name__ == "__main__":
    main()
