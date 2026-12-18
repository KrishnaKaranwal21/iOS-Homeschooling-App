"""Synthetic children and their weeks.

Writes event logs in the format of schema/learning_event.schema.json, with real topic IDs from the app's
NIOSSyllabus.json. Each Monday a Python copy of the rule-based planner (RuleBasedPlanEngine.swift) plans the week; then
each child works through each day's tasks according to hidden traits the model has to learn:

- an archetype, as in the Swift simulation (steady, slow, fast, skips Fridays), one whose effort fades over weeks,
  and one who avoids one subject almost entirely;
- how much they like each subject, and how fast they are in it;
- stamina: after this many minutes in a day, finishing more gets less likely;
- patience: tasks that run long for them are left undone more often;
- weekday habits, days off, the hour they like to work, a boost as the exam nears, and help from a parent.

Planned minutes are varied around the rule planner's even split, so the data covers the shorter and longer tasks the
adaptive planner makes. Once topics are finished, some tasks revise them (more as the exam nears), as the adaptive
planner does; revision is a little easier and quicker. None of this is real data about real children.

Usage: python -m learnook_ml.simulate [--children 1500] [--weeks 8] [--seed 1] [--out data/sim]
"""

import argparse
import json
import math
import random
import uuid
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

from .learner_profile import DAY_NAMES
from .syllabus import subject_key, subjects_for

#: Monday 4 January 2027, the start used by the Swift simulation.
START = date(2027, 1, 4)
TIME_ZONE = "+05:30"
TZ = timezone(timedelta(hours=5, minutes=30))

ARCHETYPES = ("steady", "slow", "fast", "skipsFridays", "fadesOut", "avoidsSubject")
#: Revision is familiar work: this much easier (logit) and quicker (pace factor) than new learning.
REVISION_EASE = 0.6
REVISION_PACE = 0.8
LEARNING_DAYS = (("Mon", "Tue", "Thu", "Fri"), ("Mon", "Wed", "Fri"), ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat"),
                 ("Mon", "Tue", "Wed", "Thu", "Fri"))
LEVELS = ("Level A", "Level B", "Level C", "Grade 10", "Grade 12")


@dataclass
class Child:
    id: str
    archetype: str
    level: str
    subjects: list
    hours_per_day: int
    support_hours: int
    learning_days: tuple
    exam_date: date | None
    # Hidden traits.
    base: float
    affinity: dict
    pace: dict
    weekday_effect: dict
    stamina: float
    patience: float
    drift_per_week: float
    day_off_chance: float
    preferred_hour: int
    report_chance: float
    rate_chance: float
    #: Share of tasks that revise a finished topic, before the exam push.
    revision_share: float = 0.0
    completed_topics: set = field(default_factory=set)

    def meta(self) -> dict:
        return {"id": self.id, "archetype": self.archetype, "level": self.level, "subjects": self.subjects,
                "hoursPerDay": self.hours_per_day, "supportHours": self.support_hours,
                "learningDays": list(self.learning_days), "timeZone": TIME_ZONE,
                "examDate": self.exam_date.isoformat() if self.exam_date else None}


def make_uuid(rng: random.Random) -> str:
    return str(uuid.UUID(int=rng.getrandbits(128), version=4))


def make_child(rng: random.Random) -> Child:
    archetype = rng.choice(ARCHETYPES)
    level = rng.choice(LEVELS)
    options = subjects_for(level)
    verified = [s for s in options if s.planning_topics]
    source_only = [s for s in options if not s.planning_topics]
    count = rng.randint(4, 6)
    chosen = rng.sample(verified, min(len(verified), count))
    if source_only and (len(chosen) < count or rng.random() < 0.3):
        chosen.append(rng.choice(source_only))
    names = sorted({s.name for s in chosen})

    pace_centre = {"slow": 1.35, "fast": 0.75}.get(archetype, 1.0)
    base = {"steady": 2.2, "slow": 0.3, "fast": 3.0, "skipsFridays": 2.6, "fadesOut": 2.6, "avoidsSubject": 2.4}[archetype]
    weekday_effect = {day: rng.gauss(0, 0.3) for day in DAY_NAMES}
    if archetype == "skipsFridays":
        weekday_effect["Fri"] -= 5.0
    exam = START + timedelta(days=rng.randint(15, 150)) if rng.random() < 0.4 else None
    affinity = {subject_key(n): rng.gauss(0, 0.7) for n in names}
    if archetype == "avoidsSubject":
        affinity[subject_key(rng.choice(names))] -= 5.0
    return Child(
        id=make_uuid(rng), archetype=archetype, level=level, subjects=names,
        hours_per_day=rng.randint(2, 5), support_hours=rng.randint(0, 3),
        learning_days=rng.choice(LEARNING_DAYS), exam_date=exam,
        base=base + rng.gauss(0, 0.4),
        affinity=affinity,
        pace={subject_key(n): pace_centre * math.exp(rng.gauss(0, 0.15)) for n in names},
        weekday_effect=weekday_effect,
        stamina=rng.uniform(60, 200) * (0.7 if archetype == "slow" else 1.0),
        patience=rng.uniform(25, 60),
        drift_per_week=-0.6 if archetype == "fadesOut" else rng.gauss(0, 0.05),
        day_off_chance=rng.uniform(0.0, 0.1),
        preferred_hour=rng.randint(8, 17),
        report_chance=rng.uniform(0.3, 0.9),
        rate_chance=rng.uniform(0.2, 0.8),
        revision_share=rng.uniform(0.0, 0.35),
    )


def plan_week(child: Child, week_start: date, rng: random.Random) -> list:
    """RuleBasedPlanEngine for a fresh week: one task per subject on every learning day, the hours split evenly,
    the next unused verified topic in syllabus order; some tasks revise finished topics instead, as the adaptive
    planner does. Then planned minutes are varied (see the module note)."""
    used = set(child.completed_topics)
    revised = set()
    total = child.hours_per_day * 60
    tasks = []
    topics = {s.name: s.planning_topics for s in subjects_for(child.level)}
    for offset, day in enumerate(DAY_NAMES):
        if day not in child.learning_days:
            continue
        base = max(5, (total // len(child.subjects) // 5) * 5)
        remaining = total
        help_left = child.support_hours * 60  # help stays within the parent's support hours, as in the app
        for index, subject in enumerate(child.subjects):
            minutes = max(5, remaining) if index == len(child.subjects) - 1 else base
            remaining -= minutes
            day_date = week_start + timedelta(days=offset)
            # Some tasks revise a finished topic of the subject, more as the exam nears (as the app plans them).
            finished = [t for t in topics.get(subject, ()) if t in child.completed_topics and t not in revised]
            share = child.revision_share
            if child.exam_date and (child.exam_date - day_date).days >= 0:
                share = max(share, 0.7 / (1 + math.exp(0.1 * ((child.exam_date - day_date).days - 60))))
            task_type = "revision" if finished and rng.random() < share else "new"
            if task_type == "revision":
                topic = rng.choice(finished)
                revised.add(topic)
            else:
                topic = next((t for t in topics.get(subject, ()) if t not in used), None)
                if topic:
                    used.add(topic)
            if rng.random() < 0.6:
                minutes = int(round(minutes * rng.choice((0.5, 0.75, 1.25, 1.5)) / 5) * 5)
            minutes = min(90, max(10, minutes))
            if task_type == "revision":
                minutes = min(minutes, 30)
            help_minutes = max(0, min(15, minutes, help_left))
            help_left -= help_minutes
            tasks.append({"id": make_uuid(rng), "subject": subject, "topicID": topic, "taskType": task_type,
                          "day": day_date, "minutes": minutes, "help": help_minutes})
    return tasks


def stamp(day: date, hour: int, minute: int = 0) -> str:
    return datetime(day.year, day.month, day.day, hour, minute, tzinfo=TZ).isoformat()


def event(child: Child, kind: str, task: dict, at: str, rng: random.Random, **extra) -> dict:
    record = {"schemaVersion": 1, "id": make_uuid(rng), "childID": child.id, "kind": kind, "occurredAt": at,
              "taskID": task["id"], "subject": task["subject"], "topicID": task["topicID"],
              "scheduledDate": task["day"].isoformat(), "plannedMinutes": task["minutes"],
              "helpMinutes": task["help"]}
    record.update(extra)
    return record


def chance(child: Child, task: dict, week: int, done_minutes: float) -> float:
    key = subject_key(task["subject"])
    day = DAY_NAMES[task["day"].weekday()]
    logit = child.base + child.affinity[key] + child.weekday_effect[day] + child.drift_per_week * week
    logit -= 1.2 * max(0.0, done_minutes - child.stamina) / 60
    logit -= 0.5 * max(0.0, task["minutes"] * child.pace[key] - child.patience) / 15
    if task.get("taskType") == "revision":
        logit += REVISION_EASE
    if task["help"] > 0 and child.level.startswith("Level"):
        logit += 0.4
    if child.exam_date:
        days_left = (child.exam_date - task["day"]).days
        if days_left >= 0:
            logit += 1.2 / (1 + math.exp((days_left - 45) / 10))
    return 1 / (1 + math.exp(-logit))


def live_week(child: Child, tasks: list, week: int, rng: random.Random) -> list:
    events = [event(child, "planned", task, stamp(task["day"] - timedelta(days=task["day"].weekday()), 7),
                    rng, source="rules", taskType=task["taskType"]) for task in tasks]
    for day in sorted({task["day"] for task in tasks}):
        today = [task for task in tasks if task["day"] == day]
        planned = sum(task["minutes"] for task in today)
        day_off = rng.random() < child.day_off_chance
        done_minutes = 0.0
        hour = child.preferred_hour
        for task in today:
            key = subject_key(task["subject"])
            # An overloaded day sometimes makes the family take a task off.
            if rng.random() < 0.02 + 0.08 * max(0.0, planned / child.stamina - 1):
                events.append(event(child, "removed", task, stamp(day, 7, 30), rng))
                continue
            if day_off or rng.random() >= chance(child, task, week, done_minutes):
                continue
            ratio = child.pace[key] * math.exp(rng.gauss(0, 0.15))
            if task["taskType"] == "revision":
                ratio *= REVISION_PACE
            done_minutes += task["minutes"] * ratio
            hour = min(21, max(6, hour + rng.choice((0, 0, 1))))
            events.append(event(child, "completed", task, stamp(day, hour, rng.randint(0, 59)), rng))
            if task["topicID"]:
                child.completed_topics.add(task["topicID"])
            if rng.random() < child.report_chance:
                answer = "less" if ratio < 0.87 else "more" if ratio > 1.18 else "aboutRight"
                events.append(event(child, "timeReported", task, stamp(day, 21), rng, actualEstimate=answer))
            if rng.random() < child.rate_chance:
                score = -child.affinity[key] + 2 * (ratio - 1) + rng.gauss(0, 0.5)
                rating = "hard" if score > 0.8 else "easy" if score < -0.8 else "okay"
                events.append(event(child, "rated", task, stamp(day, 21, 5), rng, rating=rating))
    return events


def simulate(children: int, weeks: int, seed: int) -> tuple[list, list]:
    rng = random.Random(seed)
    metas, events = [], []
    for _ in range(children):
        child = make_child(rng)
        metas.append(child.meta())
        for week in range(weeks):
            start = START + timedelta(days=7 * week)
            events += live_week(child, plan_week(child, start, rng), week, rng)
    return metas, events


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--children", type=int, default=1500)
    parser.add_argument("--weeks", type=int, default=8)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--out", type=Path, default=Path("data/sim"))
    args = parser.parse_args()
    metas, events = simulate(args.children, args.weeks, args.seed)
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "children.json").write_text(json.dumps(metas, indent=1), encoding="utf-8")
    with (args.out / "events.jsonl").open("w", encoding="utf-8") as file:
        for record in events:
            file.write(json.dumps(record) + "\n")
    print(f"{len(metas)} children, {len(events)} events → {args.out}")


if __name__ == "__main__":
    main()
