"""Event log to training rows.

One row per planned task that has an outcome. Its features are what the app knows on the morning of the task's day:
the learner profile from every event before that midnight (`learner_profile.py`, a copy of the Swift type) plus the
task and its day. Labels: `completed` (1 or 0) and, when the family said how long it took, `pace` (time taken ÷
planned time, from the quick answer).

FEATURE_NAMES and their order are the Core ML model's input contract. The app builds the same inputs in
`Homeschool/Services/Planning/LearnerFeatures.swift`; change both together.

Usage: python -m learnook_ml.features [--data data/sim] [--out data/rows.csv]
"""

import argparse
import csv
import json
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

from .config import PACE_RATIO
from .learner_profile import DAY_NAMES, TaskTracker, in_time_order, parse_day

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
    "isRevision",           # 1 for a revision of a finished topic (taskType "revision"), else 0
)

#: Stands for "no exam date" and caps far-away dates.
NO_EXAM_DAYS = 365


def days_until_exam(exam_date: str | None, day: date) -> int:
    exam = parse_day(exam_date) if exam_date else None
    if exam is None:
        return NO_EXAM_DAYS
    return min(NO_EXAM_DAYS, max(0, (exam - day).days))


def task_features(profile, subject: str, day: date, planned_minutes: int, help_minutes: int,
                  day_tasks: int, day_minutes: int, exam_date: str | None, is_revision: bool = False) -> list:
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
        1.0 if is_revision else 0.0,
    ]


def time_zone(offset: str) -> timezone:
    """"+05:30" → a fixed-offset time zone."""
    sign = -1 if offset.startswith("-") else 1
    hours, minutes = offset.lstrip("+-").split(":")
    return timezone(sign * timedelta(hours=int(hours), minutes=int(minutes)))


def rows_from_log(events: list, child: dict) -> list:
    """Training rows for one child. `child` carries `id`, `timeZone` ("+05:30") and an optional `examDate`."""
    tz = time_zone(child.get("timeZone", "+05:30"))
    ordered = in_time_order(events)
    if not ordered:
        return []

    final = TaskTracker()
    help_minutes: dict[str, int] = {}
    task_type: dict[str, str] = {}
    for event in ordered:
        final.apply(event, tz)
        if event.get("helpMinutes") is not None and event["kind"] == "planned":
            help_minutes[event["taskID"]] = event["helpMinutes"]
        if event.get("taskType") and event["kind"] == "planned":
            task_type[event["taskID"]] = event["taskType"]
    last_day = max(datetime.fromisoformat(e["occurredAt"]).astimezone(tz).date() for e in ordered)

    # A task has an outcome when it was finished, removed, or its day passed before the log ends.
    by_day: dict[str, list] = {}
    for task_id, task in final.tasks.items():
        if task.is_withdrawn and task.completed_at is None:
            continue
        if task.completed_at is None and not task.is_removed and task.scheduled_day >= last_day.isoformat():
            continue
        by_day.setdefault(task.scheduled_day, []).append((task_id, task))

    rows = []
    tracker = TaskTracker()
    position = 0
    for day_text in sorted(by_day):
        day = parse_day(day_text)
        if day is None:
            continue
        morning = datetime(day.year, day.month, day.day, tzinfo=tz)
        while position < len(ordered) and datetime.fromisoformat(ordered[position]["occurredAt"]) < morning:
            tracker.apply(ordered[position], tz)
            position += 1
        profile = tracker.profile(morning)
        tasks = sorted(by_day[day_text], key=lambda item: item[0])
        day_minutes = sum(task.minutes for _, task in tasks)
        for task_id, task in tasks:
            features = task_features(profile, task.subject, day, task.minutes, help_minutes.get(task_id, 0),
                                     len(tasks), day_minutes, child.get("examDate"),
                                     task_type.get(task_id) == "revision")
            completed = task.completed_at is not None
            pace = PACE_RATIO[task.time_taken] if completed and task.time_taken else None
            rows.append({"childID": child["id"], "taskID": task_id, "day": day_text,
                         **dict(zip(FEATURE_NAMES, features)),
                         "completed": int(completed), "pace": "" if pace is None else pace})
    return rows


def load_simulation(folder: Path) -> tuple[list, dict]:
    children = json.loads((folder / "children.json").read_text(encoding="utf-8"))
    events: dict[str, list] = {child["id"]: [] for child in children}
    with (folder / "events.jsonl").open(encoding="utf-8") as lines:
        for line in lines:
            event = json.loads(line)
            events.setdefault(event["childID"], []).append(event)
    return children, events


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--data", type=Path, default=Path("data/sim"))
    parser.add_argument("--out", type=Path, default=Path("data/rows.csv"))
    args = parser.parse_args()
    children, events = load_simulation(args.data)
    columns = ["childID", "taskID", "day", *FEATURE_NAMES, "completed", "pace"]
    count = 0
    with args.out.open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=columns)
        writer.writeheader()
        for child in children:
            for row in rows_from_log(events[child["id"]], child):
                writer.writerow(row)
                count += 1
    print(f"{count} rows from {len(children)} children → {args.out}")


if __name__ == "__main__":
    main()
