"""Pilot files: the measures per child and the comparison by arm (learnook_ml.pilot)."""

import json
import sys
import tempfile
import unittest
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

from learnook_ml import pilot  # noqa: E402
from learnook_ml.syllabus import subjects_for  # noqa: E402


def event(kind, task, day, subject="Mathematics", minutes=30, topic=None, at_hour=9, **extra):
    record = {"schemaVersion": 1, "id": str(uuid.uuid4()), "childID": "x", "kind": kind,
              "occurredAt": f"{day}T{at_hour:02d}:00:00+05:30", "taskID": task, "subject": subject,
              "scheduledDate": day, "plannedMinutes": minutes}
    if topic:
        record["topicID"] = topic
    record.update(extra)
    return record


class PilotTests(unittest.TestCase):
    def setUp(self):
        topics = next(s for s in subjects_for("Level C") if s.name == "Mathematics").planning_topics
        # Smart plan: two tasks a week for two weeks, all finished on the day, one new topic each.
        smart = []
        for index, day in enumerate(["2027-01-04", "2027-01-06", "2027-01-11", "2027-01-13"]):
            task = f"s{index}"
            smart += [event("planned", task, day, topic=topics[index], source="adaptive", taskType="new"),
                      event("completed", task, day, topic=topics[index], at_hour=11)]
        # Usual plan: the same tasks; the first is missed and moved forward, one is removed, one finished.
        usual = [event("planned", "u0", "2027-01-04", topic=topics[0], source="rules"),
                 event("planned", "u0", "2027-01-06", topic=topics[0], at_hour=8),
                 event("completed", "u0", "2027-01-06", topic=topics[0], at_hour=11),
                 event("planned", "u1", "2027-01-11", topic=topics[1], source="rules"),
                 event("removed", "u1", "2027-01-11", topic=topics[1], at_hour=10)]
        child = {"joinedOn": "2027-01-04", "level": "Level C", "hoursPerDay": 3, "supportHours": 1,
                 "learningDays": ["Mon", "Wed"], "subjects": ["Mathematics"], "daysUntilExam": 70}
        self.file = {"format": "learnook-pilot", "version": 1, "consentVersion": 1, "appVersion": "1.0",
                     "exportedOn": "2027-01-18", "smartPlanning": True, "askAfterTicking": True,
                     "children": [dict(child, pilotID="A", arm="adaptive", events=smart),
                                  dict(child, pilotID="B", arm="rules", events=usual)]}
        self.remaining = len(topics)

    def write(self, data) -> Path:
        path = Path(tempfile.mkdtemp()) / "pilot.json"
        path.write_text(json.dumps(data))
        return path

    def test_measures_per_child(self):
        children = {c.pilot_id: c for c in pilot.results([self.write(self.file)])}
        smart, usual = children["A"], children["B"]
        self.assertEqual(smart.pilot_days, 14)
        self.assertIsNone(smart.excluded)
        self.assertAlmostEqual(smart.completion_share, 1.0)
        self.assertAlmostEqual(smart.carry_over_rate, 0.0)
        self.assertAlmostEqual(smart.topics_per_week, 2.0)
        self.assertAlmostEqual(smart.subject_coverage, 1.0)
        self.assertAlmostEqual(smart.weeks_to_finish, (self.remaining - 4) / 2.0)
        self.assertAlmostEqual(smart.weeks_to_exam, 10.0)
        # u0 missed Monday and was done Wednesday; u1 was removed.
        self.assertAlmostEqual(usual.completion_share, 0.5)
        self.assertAlmostEqual(usual.carry_over_rate, 0.5)
        self.assertAlmostEqual(usual.removals_per_week, 0.5)
        self.assertAlmostEqual(usual.subject_coverage, 0.5)

    def test_comparison_by_arm(self):
        summary = pilot.compare(pilot.results([self.write(self.file)]))
        self.assertEqual(summary["adaptive"]["children"], 1)
        self.assertEqual(summary["rules"]["children"], 1)
        self.assertAlmostEqual(summary["difference"]["completion_share"], 0.5)

    def test_short_or_switched_off_pilots_are_left_out(self):
        short = dict(self.file, exportedOn="2027-01-10")
        self.assertTrue(all(c.excluded for c in pilot.results([self.write(short)])))
        off = dict(self.file, smartPlanning=False)
        self.assertTrue(all(c.excluded for c in pilot.results([self.write(off)])))

    def test_latest_file_wins_for_a_child(self):
        older = dict(self.file, exportedOn="2027-01-11")
        children = pilot.results([self.write(self.file), self.write(older)])
        self.assertEqual(len(children), 2)
        self.assertTrue(all(c.pilot_days == 14 for c in children))

    def test_other_files_are_refused(self):
        with self.assertRaises(ValueError):
            pilot.results([self.write({"format": "something else"})])


if __name__ == "__main__":
    unittest.main()
