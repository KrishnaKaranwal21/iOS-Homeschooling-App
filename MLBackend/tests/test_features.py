"""The learner profile and model inputs, with the standard library only.

tests/fixtures/learner_features.json is also read by the app's LearnerPredictorTests, so these numbers are the
contract between the Swift and Python copies of the learner profile.
"""

import json
import random
import sys
import unittest
from datetime import date, datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

from learnook_ml import simulate  # noqa: E402
from learnook_ml.features import FEATURE_NAMES, NO_EXAM_DAYS, rows_from_log, task_features, time_zone  # noqa: E402
from learnook_ml.learner_profile import profile_from_events  # noqa: E402
from learnook_ml.syllabus import subjects  # noqa: E402

FIXTURE = json.loads((ROOT / "tests" / "fixtures" / "learner_features.json").read_text(encoding="utf-8"))
SCHEMA = json.loads((ROOT / "schema" / "learning_event.schema.json").read_text(encoding="utf-8"))


class FixtureTests(unittest.TestCase):
    def test_features_match_the_fixture(self):
        tz = time_zone(FIXTURE["timeZone"])
        self.assertEqual(FIXTURE["featureNames"], list(FEATURE_NAMES))
        for query in FIXTURE["queries"]:
            now = datetime.fromisoformat(query["now"]).astimezone(tz)
            before = [e for e in FIXTURE["events"] if datetime.fromisoformat(e["occurredAt"]) < now]
            profile = profile_from_events(before, now)
            values = task_features(profile, query["subject"], date.fromisoformat(query["day"]),
                                   query["plannedMinutes"], query["helpMinutes"], query["dayTasks"],
                                   query["dayMinutes"], query["examDate"], query.get("isRevision", False))
            for name, value in zip(FEATURE_NAMES, values):
                self.assertAlmostEqual(value, query["expected"][name], places=12, msg=f"{query['now']} {name}")
            self.assertEqual(profile.resolved_tasks, query["expectedProfile"]["resolvedTasks"])

    def test_fixture_covers_every_kind_the_app_writes(self):
        kinds = {event["kind"] for event in FIXTURE["events"]}
        self.assertEqual(kinds, {"planned", "completed", "uncompleted", "removed", "withdrawn", "restored", "moved",
                                 "minutesEdited", "timeReported", "rated"})

    def test_the_profile_reads_the_hand_written_week(self):
        tz = time_zone(FIXTURE["timeZone"])
        late = FIXTURE["queries"][-1]
        self.assertIn("fixture-topic-a", late["expectedProfile"]["hardTopicIDs"])
        now = datetime.fromisoformat(late["now"]).astimezone(tz)
        profile = profile_from_events(FIXTURE["events"], now)
        self.assertTrue(profile.has_enough_history)
        self.assertEqual(late["expected"]["daysUntilExam"], NO_EXAM_DAYS)


class SimulationTests(unittest.TestCase):
    def test_events_follow_the_schema_and_the_syllabus(self):
        rng = random.Random(5)
        child = simulate.make_child(rng)
        events = simulate.live_week(child, simulate.plan_week(child, simulate.START, rng), 0, rng)
        allowed = set(SCHEMA["properties"])
        known_topics = {topic for subject in subjects() for topic in subject.planning_topics}
        for event in events:
            self.assertTrue(set(event) <= allowed, set(event) - allowed)
            self.assertIn(event["kind"], SCHEMA["properties"]["kind"]["enum"])
            if event["topicID"] is not None:
                self.assertIn(event["topicID"], known_topics)

    def test_rows_have_every_feature_and_a_label(self):
        rng = random.Random(9)
        child = simulate.make_child(rng)
        events = []
        for week in range(3):
            start = simulate.START.fromordinal(simulate.START.toordinal() + 7 * week)
            events += simulate.live_week(child, simulate.plan_week(child, start, rng), week, rng)
        rows = rows_from_log(events, child.meta())
        self.assertGreater(len(rows), 0)
        for row in rows:
            for name in FEATURE_NAMES:
                self.assertIn(name, row)
            self.assertIn(row["completed"], (0, 1))
        # The first day has no history: every profile value is its prior.
        first = rows[0]
        self.assertEqual(first["resolvedTasks"], 0)
        self.assertEqual(first["subjectCompletion"], 0.5)


if __name__ == "__main__":
    unittest.main()
