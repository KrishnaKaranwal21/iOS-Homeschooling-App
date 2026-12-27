"""Reads the files that pilot families send (Settings > Privacy > Learning pilot in the app) and compares the smart plan
with the usual plan, on the measures in section 9 of Docs/AdaptivePlanner-HybridPlan.md. The files hold no names.

The file format is PilotExport.swift; change both together. Only the pilot counts: tasks planned from the day the family
joined up to the day before the export.

Usage: python -m learnook_ml.pilot data/pilot/*.json [--json data/pilot-summary.json]
"""

import argparse
import json
import statistics
from dataclasses import asdict, dataclass
from datetime import date, timedelta
from pathlib import Path

from .learner_profile import TaskHistory, TaskTracker, in_time_order, parse_day, parse_time
from .syllabus import subject_key, subjects_for

FORMAT = "learnook-pilot"
VERSION = 1
#: Children with less time in the pilot are reported but left out of the comparison.
MIN_PILOT_DAYS = 14
METRICS = ("completion_share", "carry_over_rate", "removals_per_week", "subject_coverage", "topics_per_week")


@dataclass
class ChildResult:
    pilot_id: str
    #: "adaptive" for the smart plan, "rules" for the usual plan.
    arm: str
    level: str
    pilot_days: int
    #: Why the child is left out of the comparison, None when included.
    excluded: str | None
    #: Share of planned minutes finished, over tasks whose day has passed.
    completion_share: float | None
    #: Share of those tasks that were missed and moved forward by the planner at least once.
    carry_over_rate: float | None
    #: Tasks the family removed, per week.
    removals_per_week: float
    #: Average share of the child's subjects with at least one finished task in a week.
    subject_coverage: float | None
    #: New topics finished per week (revision not counted).
    topics_per_week: float
    #: Weeks needed for the remaining topics at this pace, and weeks to the exam (None without one).
    weeks_to_finish: float | None
    weeks_to_exam: float | None


# --- One child ---


def child_result(child: dict, exported_on: date, smart_planning: bool) -> ChildResult:
    joined = date.fromisoformat(child["joinedOn"])
    pilot_days = max(0, (exported_on - joined).days)
    weeks = max(pilot_days, 1) / 7
    tasks = replayed_tasks(child["events"])
    subjects = {subject_key(name) for name in child["subjects"]}

    def is_in_pilot(task: TaskHistory) -> bool:
        day = parse_day(task.scheduled_day)
        return day is not None and joined <= day < exported_on

    pilot_tasks = [task for task in tasks if is_in_pilot(task)]
    # A task the planner dropped says nothing about the child.
    counted = [task for task in pilot_tasks if task.completed_at is not None or not task.is_withdrawn]
    finished = [task for task in counted if task.completed_at is not None]
    new_topics = {task.topic_id for task in finished if task.topic_id and task.task_type == "new"}
    topics_per_week = len(new_topics) / weeks
    topics_left = remaining_topics(child["level"], subjects, tasks)
    days_to_exam = child.get("daysUntilExam")

    return ChildResult(
        pilot_id=child["pilotID"], arm=child["arm"], level=child["level"], pilot_days=pilot_days,
        excluded=reason_to_exclude(smart_planning, pilot_days),
        completion_share=share(sum(task.minutes for task in finished), sum(task.minutes for task in counted)),
        carry_over_rate=share(sum(1 for task in counted if task.missed_days), len(counted)),
        removals_per_week=sum(1 for task in pilot_tasks if task.is_removed) / weeks,
        subject_coverage=subject_coverage(finished, subjects, joined, exported_on),
        topics_per_week=topics_per_week,
        weeks_to_finish=share(topics_left, topics_per_week),
        weeks_to_exam=None if days_to_exam is None else days_to_exam / 7)


def replayed_tasks(events: list) -> list[TaskHistory]:
    """Every task as it stands at the end of the log."""
    tracker = TaskTracker()
    time_zone = None
    for event in in_time_order(events):
        time_zone = time_zone or parse_time(event).tzinfo  # the family's own, from the first event
        tracker.apply(event, time_zone)
    return list(tracker.tasks.values())


def share(part: float, whole: float) -> float | None:
    """`part` ÷ `whole`, None when there is nothing to divide by."""
    return part / whole if whole else None


def reason_to_exclude(smart_planning: bool, pilot_days: int) -> str | None:
    if not smart_planning:
        return "Smart planning was off, so both arms had the usual plan"
    if pilot_days < MIN_PILOT_DAYS:
        return f"under {MIN_PILOT_DAYS} days in the pilot"
    return None


def subject_coverage(finished: list[TaskHistory], subjects: set, joined: date, end: date) -> float | None:
    """The share of the subjects with a finished task, averaged over the weeks of the pilot."""
    done_by_week: dict[date, set] = {}
    week = monday_of(joined)
    while week < end:
        done_by_week[week] = set()
        week += timedelta(weeks=1)
    if not subjects or not done_by_week:
        return None
    for task in finished:
        done_by_week[monday_of(parse_day(task.scheduled_day))].add(subject_key(task.subject))
    return statistics.fmean(len(done & subjects) / len(subjects) for done in done_by_week.values())


def monday_of(day: date) -> date:
    return day - timedelta(days=day.weekday())


def remaining_topics(level: str, subjects: set, tasks: list[TaskHistory]) -> int:
    """Topics of the child's subjects that were never finished, before the pilot either."""
    finished = {task.topic_id for task in tasks if task.completed_at is not None}
    return sum(1 for subject in subjects_for(level) if subject_key(subject.name) in subjects
               for topic in subject.planning_topics if topic not in finished)


# --- All children ---


def load(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("format") != FORMAT or data.get("version") != VERSION:
        raise ValueError(f"{path}: not a {FORMAT} v{VERSION} file")
    return data


def results(files: list[Path]) -> list[ChildResult]:
    """One result per child; a child sent in several files counts once, from the latest file."""
    latest: dict = {}
    for path in files:
        data = load(path)
        exported_on = date.fromisoformat(data["exportedOn"])
        for child in data["children"]:
            previous = latest.get(child["pilotID"])
            if previous is None or exported_on >= previous[0]:
                latest[child["pilotID"]] = (exported_on, child, data["smartPlanning"])
    return [child_result(child, exported_on, smart_planning) for exported_on, child, smart_planning in latest.values()]


def compare(children: list[ChildResult]) -> dict:
    """The average of each measure for both plans, over the children who count, and smart minus usual."""
    summary = {arm: averages([child for child in children if child.arm == arm and child.excluded is None])
               for arm in ("adaptive", "rules")}
    summary["difference"] = {}
    for metric in METRICS + ("on_track_for_exam",):
        smart, usual = summary["adaptive"][metric], summary["rules"][metric]
        summary["difference"][metric] = None if smart is None or usual is None else smart - usual
    return summary


def averages(children: list[ChildResult]) -> dict:
    def average(values) -> float | None:
        known = [value for value in values if value is not None]
        return statistics.fmean(known) if known else None

    return {"children": len(children),
            **{metric: average(getattr(child, metric) for child in children) for metric in METRICS},
            "on_track_for_exam": average(is_on_track(child) for child in children)}


def is_on_track(child: ChildResult) -> bool | None:
    """Whether the child finishes the topics before the exam at this pace, None when that is unknown."""
    if child.weeks_to_finish is None or child.weeks_to_exam is None:
        return None
    return child.weeks_to_finish <= child.weeks_to_exam


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--json", type=Path, help="also write children and summary here")
    args = parser.parse_args()
    children = results(args.files)
    summary = compare(children)
    smart, usual, difference = summary["adaptive"], summary["rules"], summary["difference"]

    print(f"{len(children)} children, {sum(1 for child in children if child.excluded)} left out of the comparison")
    print(f"{'measure':<22}{'smart plan':>12}{'usual plan':>12}{'difference':>12}")
    for metric in METRICS + ("on_track_for_exam",):
        cells = [smart[metric], usual[metric], difference[metric]]
        print(f"{metric:<22}" + "".join(f"{'-' if cell is None else format(cell, '.3f'):>12}" for cell in cells))
    print(f"{'children':<22}{smart['children']:>12}{usual['children']:>12}")
    print("Few children per arm means these differences are not yet reliable.")
    if args.json:
        args.json.write_text(json.dumps({"children": [asdict(c) for c in children], "summary": summary}, indent=2))


if __name__ == "__main__":
    main()
