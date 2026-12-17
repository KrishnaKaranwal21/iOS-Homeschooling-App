"""Read the app's bundled syllabus, the only source of topic IDs (Homeschool/Resources/NIOSSyllabus.json)."""

import json
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

SYLLABUS_PATH = Path(__file__).resolve().parents[3] / "Homeschool" / "Resources" / "NIOSSyllabus.json"


@dataclass(frozen=True)
class Subject:
    level: str
    name: str
    coverage: str
    #: Topic IDs the planner may use, in syllabus order. Empty for source-only subjects.
    planning_topics: tuple


def subject_key(name: str) -> str:
    """Mirror of LearningProgress.subjectKey in the app."""
    key = name.strip().lower()
    if key in ("math", "maths", "mathematics"):
        return "mathematics"
    if key in ("coding", "computer skills"):
        return "computer skills"
    if key in ("art", "art & craft", "art and craft"):
        return "art & craft"
    return key


@lru_cache(maxsize=1)
def subjects() -> tuple:
    """Every subject in the catalogue. Planning topics follow SyllabusSubject.planningTopics: only verified
    coverage ("lessons" or "outline"), and optional chapters are left out."""
    catalogue = json.loads(SYLLABUS_PATH.read_text(encoding="utf-8"))
    result = []
    for subject in catalogue["subjects"]:
        topics = ()
        if subject["coverage"] in ("lessons", "outline"):
            topics = tuple(topic["id"] for chapter in subject["chapters"] if chapter.get("isOptional") is not True
                           for topic in chapter["topics"])
        result.append(Subject(subject["level"], subject["name"], subject["coverage"], topics))
    return tuple(result)


def levels() -> list:
    return sorted({subject.level for subject in subjects()})


def subjects_for(level: str) -> list:
    return [subject for subject in subjects() if subject.level == level]
