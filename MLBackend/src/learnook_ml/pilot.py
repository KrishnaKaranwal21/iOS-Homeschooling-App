"""Phase 6 pilot: read the anonymised files families send (Settings > Privacy > Learning pilot in the app) and
compare the smart plan with the usual plan, child by child, on the measures in section 9 of
Docs/AdaptivePlanner-HybridPlan.md.

The file format is PilotExport.swift; change both together. Only the pilot period counts: tasks scheduled from the
day the family joined up to the day before the export.

    python -m learnook_ml.pilot data/pilot/*.json            # table by arm
    python -m learnook_ml.pilot data/pilot/*.json --json out.json
"""

import argparse
import json
import statistics
from dataclasses import asdict, dataclass
from datetime import date, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

from .learner_profile import TaskTracker, parse_day, parse_time, sorted_events
from .syllabus import subject_key, subjects_for

FORMAT = "learnook-pilot"
VERSION = 1
#: Children with less pilot time than this are reported but left out of the comparison.
MIN_PILOT_DAYS = 14
METRICS = ("completion_share", "carry_over_rate", "removals_per_week", "subject_coverage", "topics_per_week")


@dataclass
class ChildResult:
    pilot_id: str
    arm: str
    level: str
    pilot_days: int
    #: Left out of the comparison, and why (None when included).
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


def load(path: Path) -> dict:
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    if data.get("format") != FORMAT or data.get("version") != VERSION:
        raise ValueError(f"{path}: not a {FORMAT} v{VERSION} file")
    return data


def child_result(child: dict, exported_on: date, smart_planning: bool) -> ChildResult:
    joined = date.fromisoformat(child["joinedOn"])
    end = exported_on  # tasks before this day have an outcome
    pilot_days = max(0, (end - joined).days)
    weeks = max(pilot_days, 1) / 7

    events = sorted_events(child["events"])
    tz = parse_time(events[0]["occurredAt"]).tzinfo if events else ZoneInfo("UTC")
    tracker = TaskTracker()
    task_type: dict = {}
    for event in events:
        tracker.apply(event, tz)
        if event.get("taskType"):
            task_type[event["taskID"]] = event["taskType"]

    def in_pilot(day: str) -> bool:
        value = parse_day(day)
        return value is not None and joined <= value < end

    planned = finished = 0
    carried = resolved = 0
    removals = 0
    done_by_week: dict = {}
    new_topics = set()
    for task_id, task in tracker.tasks.items():
        if task.removed and in_pilot(task.scheduled_day):
            removals += 1
        if not in_pilot(task.scheduled_day) or (task.withdrawn and task.completed_at is None):
            continue
        resolved += 1
        planned += task.minutes
        if task.missed_days:
            carried += 1
        if task.completed_at is not None:
            finished += task.minutes
            day = parse_day(task.scheduled_day)
            week = day - timedelta(days=day.weekday())
            done_by_week.setdefault(week, set()).add(subject_key(task.subject))
            if task.topic_id and task_type.get(task_id, "new") == "new":
                new_topics.add(task.topic_id)

    chosen = {subject_key(name) for name in child["subjects"]}
    weeks_in_pilot = []
    week = joined - timedelta(days=joined.weekday())
    while week < end:
        weeks_in_pilot.append(week)
        week += timedelta(days=7)
    coverage = None
    if chosen and weeks_in_pilot:
        coverage = statistics.fmean(len(done_by_week.get(w, set()) & chosen) / len(chosen) for w in weeks_in_pilot)

    # Pace against the exam: every verified topic of the child's subjects not finished yet (ever).
    finished_ever = {task.topic_id for task in tracker.tasks.values() if task.completed_at is not None and task.topic_id}
    syllabus = [s for s in subjects_for(child["level"]) if subject_key(s.name) in chosen]
    remaining = sum(1 for s in syllabus for topic in s.planning_topics if topic not in finished_ever)
    pace = len(new_topics) / weeks
    weeks_to_finish = remaining / pace if pace > 0 else None
    days_to_exam = child.get("daysUntilExam")

    excluded = None
    if not smart_planning:
        excluded = "Smart planning was off, so both arms had the usual plan"
    elif pilot_days < MIN_PILOT_DAYS:
        excluded = f"under {MIN_PILOT_DAYS} days in the pilot"

    return ChildResult(
        pilot_id=child["pilotID"], arm=child["arm"], level=child["level"], pilot_days=pilot_days, excluded=excluded,
        completion_share=finished / planned if planned else None,
        carry_over_rate=carried / resolved if resolved else None,
        removals_per_week=removals / weeks, subject_coverage=coverage, topics_per_week=pace,
        weeks_to_finish=weeks_to_finish, weeks_to_exam=days_to_exam / 7 if days_to_exam is not None else None)


def results(files: list) -> list:
    """One result per child; a child sent in several files counts once, from the latest file."""
    latest: dict = {}
    for path in files:
        data = load(path)
        exported_on = date.fromisoformat(data["exportedOn"])
        for child in data["children"]:
            previous = latest.get(child["pilotID"])
            if previous is None or exported_on >= previous[0]:
                latest[child["pilotID"]] = (exported_on, child, data["smartPlanning"])
    return [child_result(child, exported_on, smart) for exported_on, child, smart in latest.values()]


def compare(children: list) -> dict:
    """Mean of each measure by arm, over the children included, and smart minus usual."""
    summary: dict = {}
    for arm in ("adaptive", "rules"):
        included = [c for c in children if c.arm == arm and c.excluded is None]
        summary[arm] = {"children": len(included)}
        for metric in METRICS:
            values = [getattr(c, metric) for c in included if getattr(c, metric) is not None]
            summary[arm][metric] = statistics.fmean(values) if values else None
        on_track = [c.weeks_to_finish <= c.weeks_to_exam for c in included
                    if c.weeks_to_finish is not None and c.weeks_to_exam is not None]
        summary[arm]["on_track_for_exam"] = sum(on_track) / len(on_track) if on_track else None
    summary["difference"] = {
        metric: (summary["adaptive"][metric] - summary["rules"][metric])
        if summary["adaptive"][metric] is not None and summary["rules"][metric] is not None else None
        for metric in METRICS + ("on_track_for_exam",)}
    return summary


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--json", type=Path, help="also write children and summary here")
    args = parser.parse_args()
    children = results(args.files)
    summary = compare(children)
    excluded = [c for c in children if c.excluded]
    print(f"{len(children)} children, {len(excluded)} left out of the comparison")
    print(f"{'measure':<22}{'smart plan':>12}{'usual plan':>12}{'difference':>12}")
    for metric in METRICS + ("on_track_for_exam",):
        cells = [summary["adaptive"][metric], summary["rules"][metric], summary["difference"][metric]]
        print(f"{metric:<22}" + "".join(f"{v:>12.3f}" if v is not None else f"{'-':>12}" for v in cells))
    print(f"{'children':<22}{summary['adaptive']['children']:>12}{summary['rules']['children']:>12}")
    print("Few children per arm means these differences are not yet reliable.")
    if args.json:
        args.json.write_text(json.dumps({"children": [asdict(c) for c in children], "summary": summary}, indent=2))


if __name__ == "__main__":
    main()
