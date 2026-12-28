"""The planner's numbers that the training code needs too.

They repeat PlanningConfig.swift in the app. Change both together: tests/test_layout.py compares them.
"""

#: Evidence loses half its weight every three weeks.
HALF_LIFE_DAYS = 21.0

#: The adaptive planner starts once a child has this much history.
MIN_RESOLVED_TASKS = 10
MIN_HISTORY_DAYS = 14

#: "Recent completion" looks back this many days.
RECENT_DAYS = 7

#: How long a parent helps with a planned task, when their support hours allow it.
HELP_MINUTES_PER_TASK = 15

#: Revision takes over as the exam comes closer: 1 / (1 + e^(steepness × (days until the exam − midpoint))).
REVISION_MIDPOINT_DAYS = 60.0
REVISION_STEEPNESS = 0.1
#: Revision never takes more than this share of the planned tasks.
MAX_REVISION_SHARE = 0.7
#: A revision task is never longer than this.
REVISION_MAX_MINUTES = 30

#: What the family's quick time answer means compared with the planned minutes.
PACE_RATIO = {"less": 0.75, "aboutRight": 1.0, "more": 1.4}
