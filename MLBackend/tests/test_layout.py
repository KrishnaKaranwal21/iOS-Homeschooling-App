"""Checks of what this folder shares with the app. They need only the standard library, so they run without the ML
packages."""

import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

from learnook_ml import config  # noqa: E402

APP = ROOT.parent / "Homeschool"


class SchemaTests(unittest.TestCase):
    def test_event_schema_is_valid_json_with_required_fields(self):
        schema = json.loads((ROOT / "schema" / "learning_event.schema.json").read_text(encoding="utf-8"))
        for field in schema["required"]:
            self.assertIn(field, schema["properties"])
        self.assertIn("completed", schema["properties"]["kind"]["enum"])


class ConfigTests(unittest.TestCase):
    def test_shared_numbers_are_the_same_as_in_the_app(self):
        swift = (APP / "Services" / "Planning" / "PlanningConfig.swift").read_text(encoding="utf-8")
        shared = {"halfLifeDays": config.HALF_LIFE_DAYS,
                  "minimumResolvedTasks": config.MIN_RESOLVED_TASKS,
                  "minimumHistoryDays": config.MIN_HISTORY_DAYS,
                  "recentDays": config.RECENT_DAYS,
                  "helpMinutesPerTask": config.HELP_MINUTES_PER_TASK,
                  "revisionMidpointDays": config.REVISION_MIDPOINT_DAYS,
                  "revisionSteepness": config.REVISION_STEEPNESS,
                  "maxRevisionShare": config.MAX_REVISION_SHARE,
                  "revisionMaxMinutes": config.REVISION_MAX_MINUTES}
        for name, value in shared.items():
            self.assertIn(f"static let {name} = {value}\n", swift)
        for answer, ratio in config.PACE_RATIO.items():
            self.assertIn(f"case .{answer}: {ratio}\n", swift)


class SyllabusTests(unittest.TestCase):
    """The topic IDs come from the app's bundled syllabus, so it must stay readable from here."""

    def test_syllabus_has_unique_topic_ids(self):
        catalogue = json.loads((APP / "Resources" / "NIOSSyllabus.json").read_text(encoding="utf-8"))
        ids = [topic["id"] for subject in catalogue["subjects"]
               for chapter in subject["chapters"] for topic in chapter["topics"]]
        self.assertGreater(len(ids), 0)
        self.assertEqual(len(ids), len(set(ids)))


if __name__ == "__main__":
    unittest.main()
