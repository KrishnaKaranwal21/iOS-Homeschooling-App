"""Checks that need only the standard library, so they run before the ML dependencies are installed."""

import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

from learnook_ml import config  # noqa: E402

SYLLABUS = ROOT.parent / "Homeschool" / "Resources" / "NIOSSyllabus.json"


class SchemaTests(unittest.TestCase):
    def test_event_schema_is_valid_json_with_required_fields(self):
        schema = json.loads((ROOT / "schema" / "learning_event.schema.json").read_text(encoding="utf-8"))
        for field in schema["required"]:
            self.assertIn(field, schema["properties"])
        self.assertIn("completed", schema["properties"]["kind"]["enum"])


class ConfigTests(unittest.TestCase):
    def test_limits_are_consistent(self):
        self.assertLess(config.LIMITS.min_task_minutes, config.LIMITS.max_task_minutes)
        self.assertGreater(config.LIMITS.max_tasks_per_day, 0)
        self.assertTrue(0 < config.REVISION.max_revision_share <= 1)


class SyllabusTests(unittest.TestCase):
    """The backend reads topic IDs from the app's bundled syllabus; it must stay readable from here."""

    def test_syllabus_has_unique_topic_ids(self):
        catalogue = json.loads(SYLLABUS.read_text(encoding="utf-8"))
        ids = [topic["id"] for subject in catalogue["subjects"]
               for chapter in subject["chapters"] for topic in chapter["topics"]]
        self.assertGreater(len(ids), 0)
        self.assertEqual(len(ids), len(set(ids)))


if __name__ == "__main__":
    unittest.main()
