"""Reads the app's bundled syllabus (Homeschool/Resources/NIOSSyllabus.json), the only source of topic IDs."""

import json
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

SYLLABUS_PATH = Path(__file__).resolve().parents[3] / "Homeschool" / "Resources" / "NIOSSyllabus.json"

#: Other names families use for a subject.
OTHER_NAMES = {"math": "mathematics", "maths": "mathematics", "coding": "computer skills",
               "art": "art & craft", "art and craft": "art & craft"}


@dataclass(frozen=True)
class Subject:
    level: str
    name: str
    #: Topic IDs the planner may use, in syllabus order. Empty when the syllabus only names the source.
    planning_topics: tuple


def subject_key(name: str) -> str:
    """One name for each subject, whatever the family calls it. A copy of LearningProgress.subjectKey in the app."""
    key = name.strip().lower()
    return OTHER_NAMES.get(key, key)


@lru_cache(maxsize=1)
def subjects() -> tuple:
    """Every subject of every level."""
    catalogue = json.loads(SYLLABUS_PATH.read_text(encoding="utf-8"))
    return tuple(Subject(entry["level"], entry["name"], planning_topics(entry)) for entry in catalogue["subjects"])


def planning_topics(entry: dict) -> tuple:
    """As SyllabusSubject.planningTopics in the app: only subjects with checked topics, without optional chapters."""
    if entry["coverage"] not in ("lessons", "outline"):
        return ()
    return tuple(topic["id"] for chapter in entry["chapters"] if not chapter.get("isOptional")
                 for topic in chapter["topics"])


def subjects_for(level: str) -> list:
    return [subject for subject in subjects() if subject.level == level]
