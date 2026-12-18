"""Writes tests/fixtures/learner_features.json: a child's event log and the model inputs Python computes from it.

The app's LearnerPredictorTests read the same file and must compute the same inputs, which keeps the Swift and Python
copies of the learner profile in step. Two simulated weeks, then a third week written by hand so every event kind
appears: a task missed and re-planned later, one finished then undone, one moved and shortened, one removed and put
back, one withdrawn by the planner and one removed for good.

Run from MLBackend/: python3 tests/make_learner_fixture.py
"""

import json
import random
import sys
from datetime import date, datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

from learnook_ml import simulate  # noqa: E402
from learnook_ml.features import FEATURE_NAMES, task_features, time_zone  # noqa: E402
from learnook_ml.learner_profile import profile_from_events  # noqa: E402

OUT = ROOT / "tests" / "fixtures" / "learner_features.json"


def hand_written_week(child, rng) -> list:
    events = []

    def task(subject, day, minutes=30, topic=None):
        return {"id": simulate.make_uuid(rng), "subject": subject, "topicID": topic, "day": day,
                "minutes": minutes, "help": 10}

    def add(kind, item, at, **extra):
        events.append(simulate.event(child, kind, item, at, rng, **extra))

    monday = date(2027, 1, 18)
    stamp = simulate.stamp
    maths, science, english, social, dropped, removed = child.subjects[0], child.subjects[1 % len(child.subjects)], \
        "English", "Social Science", child.subjects[0], child.subjects[0]
    a = task(maths, monday, topic="fixture-topic-a")
    b = task(science, monday + timedelta(days=1))
    c = task(english, monday + timedelta(days=2))
    d = task(social, monday + timedelta(days=3), minutes=45)
    e = task(dropped, monday + timedelta(days=4))
    f = task(removed, monday + timedelta(days=4), minutes=20)
    for item in (a, b, c, d, e, f):
        add("planned", item, stamp(monday, 7), source="rules")
    # Monday's task is missed, then the planner moves it to Wednesday.
    moved_a = dict(a, day=monday + timedelta(days=2))
    add("planned", moved_a, stamp(monday + timedelta(days=1), 8), source="adaptive")
    add("completed", moved_a, stamp(monday + timedelta(days=2), 10))
    add("timeReported", moved_a, stamp(monday + timedelta(days=2), 21), actualEstimate="more")
    add("rated", moved_a, stamp(monday + timedelta(days=2), 21, 5), rating="hard")
    # Finished, then undone.
    add("completed", b, stamp(monday + timedelta(days=1), 11))
    add("uncompleted", b, stamp(monday + timedelta(days=1), 12))
    # Moved to Thursday by the family and shortened.
    add("moved", c, stamp(monday + timedelta(days=1), 18), fromDate=c["day"].isoformat(),
        toDate=(monday + timedelta(days=3)).isoformat())
    c_thursday = dict(c, day=monday + timedelta(days=3))
    add("minutesEdited", c_thursday, stamp(monday + timedelta(days=1), 18, 1), oldMinutes=30, newMinutes=20)
    add("completed", c_thursday, stamp(monday + timedelta(days=3), 9))
    add("timeReported", c_thursday, stamp(monday + timedelta(days=3), 21), actualEstimate="less")
    add("rated", c_thursday, stamp(monday + timedelta(days=3), 21, 5), rating="easy")
    # Removed, put back, finished.
    add("removed", d, stamp(monday + timedelta(days=3), 7, 30))
    add("restored", d, stamp(monday + timedelta(days=3), 7, 35))
    add("completed", d, stamp(monday + timedelta(days=3), 15))
    # Withdrawn by the planner; removed by the family.
    add("withdrawn", e, stamp(monday + timedelta(days=2), 8))
    add("removed", f, stamp(monday + timedelta(days=4), 7, 30))
    return events


def queries(child, events) -> list:
    tz = time_zone(simulate.TIME_ZONE)
    cases = [
        ("2027-01-04T00:00:00+05:30", child.subjects[0], "2027-01-04", 30, 15, 5, 150, None),
        ("2027-01-11T00:00:00+05:30", child.subjects[0], "2027-01-11", 45, 0, 4, 160, "2027-03-01"),
        ("2027-01-18T00:00:00+05:30", child.subjects[-1], "2027-01-19", 20, 10, 3, 90, "2027-01-30"),
        ("2027-01-21T06:00:00+05:30", "English", "2027-01-21", 25, 0, 2, 70, None),
        ("2027-01-25T00:00:00+05:30", child.subjects[0], "2027-01-29", 60, 15, 5, 240, "2026-12-01"),
        ("2027-01-25T00:00:00+05:30", "Maths", "2027-01-30", 15, 15, 1, 15, "2028-06-01"),
        ("2027-02-01T00:00:00+05:30", child.subjects[0], "2027-02-01", 20, 0, 3, 80, "2027-03-01", True),
        ("2027-02-15T09:30:00+05:30", child.subjects[1 % len(child.subjects)], "2027-02-15", 30, 5, 4, 120, None),
    ]
    result = []
    for now_text, subject, day_text, minutes, help_minutes, day_tasks, day_minutes, exam, *revision in cases:
        is_revision = bool(revision and revision[0])
        now = datetime.fromisoformat(now_text).astimezone(tz)
        before = [event for event in events if datetime.fromisoformat(event["occurredAt"]) < now]
        profile = profile_from_events(before, now)
        features = task_features(profile, subject, date.fromisoformat(day_text), minutes, help_minutes, day_tasks,
                                 day_minutes, exam, is_revision)
        result.append({
            "now": now_text, "subject": subject, "day": day_text, "plannedMinutes": minutes,
            "helpMinutes": help_minutes, "dayTasks": day_tasks, "dayMinutes": day_minutes, "examDate": exam,
            "isRevision": is_revision,
            "expected": dict(zip(FEATURE_NAMES, features)),
            "expectedProfile": {"resolvedTasks": profile.resolved_tasks, "historyDays": profile.history_days,
                                "preferredHour": profile.preferred_hour,
                                "hasEnoughHistory": profile.has_enough_history,
                                "hardTopicIDs": sorted(profile.hard_topic_ids)},
        })
    return result


def main() -> None:
    rng = random.Random(2027)
    child = simulate.make_child(rng)
    events = []
    for week in range(2):
        start = simulate.START + timedelta(days=7 * week)
        events += simulate.live_week(child, simulate.plan_week(child, start, rng), week, rng)
    events += hand_written_week(child, rng)
    fixture = {"note": "Written by tests/make_learner_fixture.py. Do not edit by hand.",
               "timeZone": simulate.TIME_ZONE, "featureNames": list(FEATURE_NAMES), "events": events,
               "queries": queries(child, events)}
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(fixture, indent=1) + "\n", encoding="utf-8")
    print(f"{len(events)} events, {len(fixture['queries'])} queries → {OUT}")


if __name__ == "__main__":
    main()
