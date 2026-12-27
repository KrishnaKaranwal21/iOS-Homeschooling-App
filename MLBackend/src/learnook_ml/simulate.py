"""Made-up children and their weeks, to train the model on. None of this is data about real children.

Writes event logs in the format of schema/learning_event.schema.json, with real topic IDs from the app's syllabus.
Every Monday a Python copy of the rule-based planner (RuleBasedPlanEngine.swift) plans the week. Then each child works
through the tasks of each day, following hidden traits that the model has to find out:

- an archetype, as in the Swift simulation (steady, slow, fast, skips Fridays), one whose effort fades over the weeks
  and one who avoids one subject almost entirely;
- how much they like each subject, and how fast they are in it;
- stamina: after this many minutes in a day, finishing more gets less likely;
- patience: tasks that run long for them are left undone more often;
- weekday habits, days off, the hour they like to work, a boost as the exam nears, and help from a parent.

Two things go beyond the rule-based planner, because the adaptive planner does them. Planned minutes vary around the
even split, so the data covers shorter and longer tasks too. And once topics are finished, some tasks revise them, more
as the exam nears.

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

from . import config
from .learner_profile import DAY_NAMES
from .syllabus import subject_key, subjects_for

#: Monday 4 January 2027, the start used by the Swift simulation.
START = date(2027, 1, 4)
TIME_ZONE = "+05:30"
TZ = timezone(timedelta(hours=5, minutes=30))

LEVELS = ("Level A", "Level B", "Level C", "Grade 10", "Grade 12")
LEARNING_DAYS = (("Mon", "Tue", "Thu", "Fri"), ("Mon", "Wed", "Fri"), ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat"),
                 ("Mon", "Tue", "Wed", "Thu", "Fri"))

#: How likely each archetype finishes a task, before everything else is counted. This and all other effects on the
#: chance are added up on a scale where 0 means one in two, 2.2 nine in ten and -2.2 one in ten (see `probability`).
BASE_SCORE = {"steady": 2.2, "slow": 0.3, "fast": 3.0, "skipsFridays": 2.6, "fadesOut": 2.6, "avoidsSubject": 2.4}
#: Time taken ÷ planned time.
USUAL_PACE = {"slow": 1.35, "fast": 0.75}
#: Revision is familiar work: this much more likely to be finished, and quicker, than new learning.
REVISION_EASE = 0.6
REVISION_PACE = 0.8


def probability(score: float) -> float:
    return 1 / (1 + math.exp(-score))


# --- A child ---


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
    #: How much they like each subject; 0 is neither.
    affinity: dict
    pace: dict
    weekday_effect: dict
    stamina: float
    patience: float
    drift_per_week: float
    day_off_chance: float
    preferred_hour: int
    #: How often the family answers "how long did it take?" and "how did it feel?".
    report_chance: float
    rate_chance: float
    #: Share of tasks that revise a finished topic, before the exam push.
    revision_share: float
    completed_topics: set = field(default_factory=set)

    def meta(self) -> dict:
        """What the app would know about the child."""
        return {"id": self.id, "archetype": self.archetype, "level": self.level, "subjects": self.subjects,
                "hoursPerDay": self.hours_per_day, "supportHours": self.support_hours,
                "learningDays": list(self.learning_days), "timeZone": TIME_ZONE,
                "examDate": self.exam_date.isoformat() if self.exam_date else None}

    def days_until_exam(self, day: date) -> int | None:
        """None without an exam date, and once the exam has started."""
        if self.exam_date is None or self.exam_date < day:
            return None
        return (self.exam_date - day).days


def make_uuid(rng: random.Random) -> str:
    return str(uuid.UUID(int=rng.getrandbits(128), version=4))


def make_child(rng: random.Random) -> Child:
    # The order of the random draws matters: with another order the same seed gives other children, and the fixture that
    # the app's tests read has to be written again.
    archetype = rng.choice(tuple(BASE_SCORE))
    level = rng.choice(LEVELS)
    subjects = choose_subjects(level, rng)

    weekday_effect = {day: rng.gauss(0, 0.3) for day in DAY_NAMES}
    if archetype == "skipsFridays":
        weekday_effect["Fri"] -= 5.0
    exam_date = START + timedelta(days=rng.randint(15, 150)) if rng.random() < 0.4 else None
    affinity = {subject_key(name): rng.gauss(0, 0.7) for name in subjects}
    if archetype == "avoidsSubject":
        affinity[subject_key(rng.choice(subjects))] -= 5.0

    return Child(
        id=make_uuid(rng), archetype=archetype, level=level, subjects=subjects,
        hours_per_day=rng.randint(2, 5), support_hours=rng.randint(0, 3),
        learning_days=rng.choice(LEARNING_DAYS), exam_date=exam_date,
        base=BASE_SCORE[archetype] + rng.gauss(0, 0.4),
        affinity=affinity,
        pace={subject_key(name): USUAL_PACE.get(archetype, 1.0) * math.exp(rng.gauss(0, 0.15)) for name in subjects},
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


def choose_subjects(level: str, rng: random.Random) -> list:
    """Four to six subjects with checked topics, sometimes one whose topics the syllabus doesn't list."""
    options = subjects_for(level)
    with_topics = [subject for subject in options if subject.planning_topics]
    without_topics = [subject for subject in options if not subject.planning_topics]
    count = rng.randint(4, 6)
    chosen = rng.sample(with_topics, min(len(with_topics), count))
    if without_topics and (len(chosen) < count or rng.random() < 0.3):
        chosen.append(rng.choice(without_topics))
    return sorted({subject.name for subject in chosen})


# --- A week's plan ---


@dataclass(frozen=True)
class Task:
    id: str
    subject: str
    topic_id: str | None
    day: date
    minutes: int
    help_minutes: int
    is_revision: bool = False


def plan_week(child: Child, week_start: date, rng: random.Random) -> list[Task]:
    """RuleBasedPlanEngine for a fresh week: every learning day has one task for each subject, the hours are split
    evenly, and each subject goes on with its next topic. Revision and varied minutes come on top of that."""
    topics = {subject.name: subject.planning_topics for subject in subjects_for(child.level)}
    even_split = max(5, (child.hours_per_day * 60 // len(child.subjects) // 5) * 5)
    used = set(child.completed_topics)
    revised = set()
    tasks = []
    for offset, weekday in enumerate(DAY_NAMES):
        if weekday not in child.learning_days:
            continue
        day = week_start + timedelta(days=offset)
        help_left = child.support_hours * 60  # help stays within the parent's support hours, as in the app
        for subject in child.subjects:
            finished = [t for t in topics[subject] if t in child.completed_topics and t not in revised]
            is_revision = bool(finished) and rng.random() < revision_share(child, day)
            if is_revision:
                topic = rng.choice(finished)
                revised.add(topic)
            else:
                topic = next((t for t in topics[subject] if t not in used), None)
                used.add(topic)

            minutes = even_split
            if subject == child.subjects[-1]:  # the last one gets what the rounding left over
                minutes = max(5, child.hours_per_day * 60 - even_split * (len(child.subjects) - 1))
            if rng.random() < 0.6:
                minutes = int(round(minutes * rng.choice((0.5, 0.75, 1.25, 1.5)) / 5) * 5)
            minutes = min(90, max(10, minutes))
            if is_revision:
                minutes = min(minutes, config.REVISION_MAX_MINUTES)
            help_minutes = max(0, min(config.HELP_MINUTES_PER_TASK, minutes, help_left))
            help_left -= help_minutes
            tasks.append(Task(make_uuid(rng), subject, topic, day, minutes, help_minutes, is_revision))
    return tasks


def revision_share(child: Child, day: date) -> float:
    """How likely a task revises a finished topic: more as the exam nears, as the app plans it."""
    days_left = child.days_until_exam(day)
    if days_left is None:
        return child.revision_share
    steps = config.REVISION_STEEPNESS * (days_left - config.REVISION_MIDPOINT_DAYS)
    return max(child.revision_share, config.MAX_REVISION_SHARE / (1 + math.exp(steps)))


# --- Living the week ---


def live_week(child: Child, tasks: list[Task], week: int, rng: random.Random) -> list:
    """The events of one week: the plan on Monday morning, then what the child does on each day."""
    events = []
    for task in tasks:
        monday = task.day - timedelta(days=task.day.weekday())
        events.append(event(child, "planned", task, stamp(monday, 7), rng, source="rules",
                            taskType="revision" if task.is_revision else "new"))
    for day in sorted({task.day for task in tasks}):
        events += live_day(child, [task for task in tasks if task.day == day], week, rng)
    return events


def live_day(child: Child, tasks: list[Task], week: int, rng: random.Random) -> list:
    events = []
    planned_minutes = sum(task.minutes for task in tasks)
    is_day_off = rng.random() < child.day_off_chance
    done_minutes = 0.0
    hour = child.preferred_hour
    for task in tasks:
        # An overloaded day sometimes makes the family take a task off.
        if rng.random() < 0.02 + 0.08 * max(0.0, planned_minutes / child.stamina - 1):
            events.append(event(child, "removed", task, stamp(task.day, 7, 30), rng))
            continue
        if is_day_off or rng.random() >= finish_chance(child, task, week, done_minutes):
            continue

        pace = child.pace[subject_key(task.subject)] * math.exp(rng.gauss(0, 0.15))
        if task.is_revision:
            pace *= REVISION_PACE
        done_minutes += task.minutes * pace
        hour = min(21, max(6, hour + rng.choice((0, 0, 1))))
        events.append(event(child, "completed", task, stamp(task.day, hour, rng.randint(0, 59)), rng))
        if task.topic_id is not None:
            child.completed_topics.add(task.topic_id)

        # In the evening the family sometimes says how long it took and how it felt.
        if rng.random() < child.report_chance:
            answer = "less" if pace < 0.87 else "more" if pace > 1.18 else "aboutRight"
            events.append(event(child, "timeReported", task, stamp(task.day, 21), rng, actualEstimate=answer))
        if rng.random() < child.rate_chance:
            effort = -child.affinity[subject_key(task.subject)] + 2 * (pace - 1) + rng.gauss(0, 0.5)
            rating = "hard" if effort > 0.8 else "easy" if effort < -0.8 else "okay"
            events.append(event(child, "rated", task, stamp(task.day, 21, 5), rng, rating=rating))
    return events


def finish_chance(child: Child, task: Task, week: int, done_minutes: float) -> float:
    """The chance that the child finishes a task, after `done_minutes` of learning on the same day."""
    key = subject_key(task.subject)
    score = child.base + child.affinity[key] + child.weekday_effect[DAY_NAMES[task.day.weekday()]] \
        + child.drift_per_week * week
    score -= 1.2 * max(0.0, done_minutes - child.stamina) / 60
    score -= 0.5 * max(0.0, task.minutes * child.pace[key] - child.patience) / 15
    if task.is_revision:
        score += REVISION_EASE
    if task.help_minutes > 0 and child.level.startswith("Level"):  # a parent's help counts for the younger children
        score += 0.4
    days_left = child.days_until_exam(task.day)
    if days_left is not None:
        score += 1.2 / (1 + math.exp((days_left - 45) / 10))
    return probability(score)


def stamp(day: date, hour: int, minute: int = 0) -> str:
    return datetime(day.year, day.month, day.day, hour, minute, tzinfo=TZ).isoformat()


def event(child: Child, kind: str, task: Task, at: str, rng: random.Random, **extra) -> dict:
    return {"schemaVersion": 1, "id": make_uuid(rng), "childID": child.id, "kind": kind, "occurredAt": at,
            "taskID": task.id, "subject": task.subject, "topicID": task.topic_id,
            "scheduledDate": task.day.isoformat(), "plannedMinutes": task.minutes, "helpMinutes": task.help_minutes,
            **extra}


# --- Everything together ---


def simulate(children: int, weeks: int, seed: int) -> tuple[list, list]:
    """What the app would know about each child, and every child's events."""
    rng = random.Random(seed)
    metas, events = [], []
    for _ in range(children):
        child = make_child(rng)
        metas.append(child.meta())
        for week in range(weeks):
            tasks = plan_week(child, START + timedelta(weeks=week), rng)
            events += live_week(child, tasks, week, rng)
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
