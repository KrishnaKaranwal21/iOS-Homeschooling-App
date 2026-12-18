# Adaptive Planner: Hybrid Model Plan

Build plan for section 13 of *Adaptive Learning Plan Recommender: ML Model Proposal* (the hybrid option).
Status: Phases 0–4 built (see the "As built" notes and section 8); 3b, 5 and 6 to do.

## 1. The split

| Part | Owned by | Decides |
|---|---|---|
| **Learner model** (ours) | Swift code + on-device statistics, later a Core ML model | How fast the child learns each subject, how much they really finish in a day, when they work, which chapters are weak. From that: **which topics, how many tasks, how long, which day** for the coming days. |
| **Foundation Model** (Apple, on-device) | `FoundationModels` framework, iOS 26+ | **Words only**: the task description (overview, small steps, materials), a child-friendly title, the parent's "why this plan" note, and turning a typed parent note into structured preferences. |
| **Rule-based planner** (exists today) | `WeeklyPlan.generatedActivities` | Fallback for a new child (cold start), for devices without the learner data, and whenever the adaptive plan fails validation. |

This is a deliberate change from 13.2 step 3 of the proposal, where the Foundation Model drafts the plan. A 3B
language model is weak at counting minutes and keeping constraints, so it should not choose topics or times. Our
model does all scheduling; the Foundation Model never sees or changes topic IDs, minutes or days. It only writes text
about a topic that our model already picked.

## 2. What the app has today (survey)

### Features that touch learning

| Area | Files | What it does now |
|---|---|---|
| Child setup | `Features/ChildSetup/*`, `Models/Family/Child.swift` | Level (A/B/C, Grade 10/12), subjects by group (core, language, skill), learning days, hours per day (1–8), parent support hours (0–8), flexible order vs set times, interests, date of birth. |
| Weekly plan | `Models/Learning/WeeklyPlan.swift`, `Features/Planner/*` | One task per subject per learning day, minutes split equally, topics taken in syllabus order. `reconciled(with:)` rebuilds only `isAutoPlanned` tasks; completed and family-edited tasks are kept. |
| Home | `Features/Home/HomeView.swift` | Today's tasks; tick to complete (`setCompleted` stores `completedAt`), remove a day's occurrence with undo, daily wrap-up card when the day is done. |
| Task detail | `Features/TaskDetail/TaskDetailSheet.swift`, `Models/NIOS/ActivityGuide.swift` | Overview, 3 steps, materials, NIOS source link. The guide is resolved when the sheet opens, from a small hand-written table plus a generic fallback. |
| Task editor | `Features/Planner/WeekTaskSheet.swift` | Pick a syllabus topic or write a manual task; set day, time, minutes, help minutes, repeat, reminder, small steps, notes. |
| Syllabus | `Models/NIOS/*`, `Resources/NIOSSyllabus.json`, `Features/Syllabus/*` | 2,809 verified topics in 1,362 chapters. Coverage per subject: `lessons` (official index), `outline` (verified exemplar) or `sourceOnly` (no topics). Topic status: not started / this week / completed. Ticking a topic adds a `isQuickCompletion` entry. |
| Progress | `Models/Learning/LearningProgress.swift`, `Features/Progress/*` | Day / week / month charts from current and archived weeks. Credits **planned** minutes of completed tasks. |
| Exams | `Models/NIOS/ExamCalendar.swift` | Registration **deadline** only for Grade 10/12. No exam date. OBE levels have no common date. |
| Storage | `State/AppState.swift`, `Services/Persistence/LocalArchive.swift` | All weeks in `UserDefaults` as JSON. Past weeks archived under `history|<childID>|<weekStart>`, so history is kept. |

Not related to learning and out of scope: Gather (events), Community, Chats, Auth. One possible later signal: a
booked Gather event on a learning day lowers that day's capacity.

### Signals we can already read

From every `WeekActivity` in current and archived weeks:

- `subject`, `syllabusTopicID` (→ chapter, chapter order, subject coverage)
- `date` (scheduled day), `time` (set time, if any), `minutes`, `helpMinutes`
- `isDone`, `completedAt` → completed or not, **same day vs late**, **time of day**
- Pending tasks on past dates → **missed**
- `isQuickCompletion` → topic marked done from the syllabus page (no time evidence)
- `smallSteps` / `notes` / `time` / `reminder` set → family customised the task

From `Child`: level, subjects, learning days, hours, support hours, flexible order, interests, age.

### Gaps that block a learner model

| Missing | Why it matters | Where it is lost today |
|---|---|---|
| Actual time spent | "Learning speed" cannot be measured; progress credits planned minutes. | Nothing records start or duration. |
| Removed tasks | A removed task is the strongest "too much / not this" signal. | `removeForDay` deletes it with no trace. |
| Rescheduled tasks | Moving a task shows the day was overloaded. | Date edits in `WeekTaskSheet` overwrite the old date. |
| Parent minute edits | The parent's own estimate of how long a topic takes. | Overwritten in place. |
| Difficulty feedback | Needed to find weak chapters and plan revision. | No easy / okay / hard input. |
| Exam date | `daysUntilExam` drives the study → revision switch. | Only the registration deadline exists; OBE has nothing. |
| PYQ bank | Revision tasks and weakness scores. | No content yet; must come from official NIOS papers. |

## 3. What "our model" learns

All per child, per subject where it makes sense, with old data fading (half-life about 3 weeks).

| Pattern | Computed from | Used for |
|---|---|---|
| **Pace** (actual ÷ planned minutes) | actual time, parent minute edits | Predicted minutes per task |
| **Topic throughput** (topics finished per week) | completed topic-linked tasks | Projected syllabus finish vs exam date |
| **Daily capacity** (tasks and minutes really finished per weekday) | completed vs planned per day | How many tasks to put on each coming day |
| **Completion probability** | completed / missed / removed, by subject, weekday, task length, position in the day | Ranking and day placement |
| **Time-of-day habit** | `completedAt` hour | Task order, reminder time |
| **Consistency** | streak, late completions, carry-overs | Load smoothing; parent nudges |
| **Chapter weakness** | "hard" ratings, overruns, repeated misses, later PYQ scores | Revision priority |
| **Family preferences** | removals, edits, parsed parent notes | Subject balance, task length limits |

### How it is modelled (in stages)

**Stage A: Bayesian learner profile (no training data needed).**
Each quantity is a small estimator that starts from a prior and updates with every event:

- completion: Beta(α, β) per subject, prior from level and population defaults, shrunk toward the child's overall rate;
- pace: log-normal ratio per subject with an exponentially weighted mean and variance;
- daily capacity: weighted mean of finished minutes per weekday;
- time of day: weighted histogram of completion hours.

This is cheap, explainable ("Maths takes Aarav about 1.3× the plan"), works from the first week, and handles cold start
by leaning on the prior until there is evidence. It is also the feature source for stage B.

**Stage B: Core ML predictor (after synthetic data + pilot).**
The proposal's GBDT with two heads, P(complete) and predicted minutes (section 5.1), trained offline in Python on
synthetic children plus pilot data, converted with `coremltools`, bundled in the app. Its inputs are the stage A
features plus task features. Output is blended with stage A, weighted by how much history the child has.

**Stage C: Topic-type bandit.**
Thompson sampling (Beta(1,1) prior) over task types (new chapter / revision / PYQ practice) and length buckets
(15 / 30 / 45 / 60 min). Reward = completed + difficulty feedback. Keeps a small amount of exploration so the plan does
not lock into one pattern.

**As built (stage B, Phase 4, 18 Dec 2026):**

- `MLBackend/`: `simulate.py` makes 1,500 synthetic children × 8 weeks (steady, slow, fast, skips Fridays, fades out),
  each with hidden traits the model must find: liking and pace per subject, stamina in a day, patience with long
  tasks, weekday habits, days off, a boost near the exam, help from a parent. Weeks come from a Python copy of the
  rule planner with real topic IDs; planned minutes are varied so the data covers what the adaptive planner makes.
  Logs use the app's event schema.
- `learner_profile.py` is a copy of `LearnerProfile`; `features.py` turns a log into one row per task with an outcome,
  using what was known that morning. 13 inputs: planned and help minutes, weekday, tasks and minutes that day, subject
  completion, overall completion, completion over the last 7 days, subject pace, weekday finish share, share of
  the subject rated hard, tasks with an outcome so far, days to the exam. `LearnerProfile` gained the three new
  estimates. The Swift and Python copies are checked against the same fixture
  (`MLBackend/tests/fixtures/learner_features.json`), every event kind included.
- Model: scikit-learn gradient-boosted trees (200 trees, depth 5), one head for P(finished) and one for log(time
  taken ÷ planned). XGBoost needs a system library (libomp) and coremltools' scikit-learn converter only supports
  old versions, so `export_coreml.py` writes the trees into Core ML itself and checks the result against
  scikit-learn (largest difference 1e-16). Output: `LearnerOutcomes.mlmodel` (426 KB, one pipeline, two outputs).
- Held-out children (330, split by child):

  | | Stage A | Model |
  |---|---|---|
  | AUC, finished | 0.696 | 0.753 |
  | F1 at 0.5 | 0.769 | 0.792 |
  | Log loss | 0.621 | 0.560 |
  | Time taken, mean error | 5.52 min | 5.08 min |

  The model is better at every amount of history for completion; for time taken only after the cold start (under 10
  tasks with an outcome stage A is slightly better: 6.56 vs 6.71 min). `LearnerPredictor` follows that.
- App: `LearnerPredictor` loads the model (CPU only, answers cached) and `AdaptivePlanEngine` asks it, per subject
  and day, how long a usual-length task will take and how likely it is to be finished; tasks below 50 % stay short.
  Without the model it falls back to the profile alone. All 37 tests pass, including the 1,000 simulated weeks.
- Caveat: these numbers come from simulated children whose behaviour we wrote, so the model is partly rediscovering
  our own assumptions. Pilot data (Phase 6) is the real test. In the Swift simulation the model changes plans only a
  little; the clearest change is that slow children get fewer forced-short tasks (59 % vs 70 % at 30 min or less),
  because the model rates their chance near 50 % rather than below it.

## 4. How the coming days are planned

Runs on-device when Home opens on a new day (`prepareHomeWeek`), after a profile change, and on "Refresh plan".
It only touches **future, pending, auto-planned** tasks (`isAutoPlanned`); today's started tasks, completed tasks and
anything the family edited stay exactly as they are.

1. **Update the profile** from events since the last run.
2. **Pacing check.** Remaining verified topics ÷ learning days left before the exam (minus a revision buffer) = required
   topics per day. Compare with observed throughput. If the child is behind, raise it to the parent with a note; never
   silently overload a day.
3. **Candidates per subject:**
   - next topics in syllabus order (a chapter is not scheduled before its predecessor; optional modules only if chosen);
   - carried-over missed topics;
   - revision of completed topics that are due (spaced intervals such as 2 / 7 / 21 days, shorter for weak chapters);
   - PYQ sets for completed chapters, once the bank exists;
   - for `sourceOnly` subjects: a generic subject task, never a made-up chapter.
4. **Score** each candidate: P(complete), syllabus order, weakness, `w_revision(daysUntilExam)` for revision and PYQ
   (logistic, T0 ≈ 60, k ≈ 0.1), family preferences, bandit sample.
5. **Schedule** the next learning days greedily by score, with constraints:
   - day minutes ≤ min(`hoursPerDay × 60`, learned daily capacity × small stretch, e.g. 1.1);
   - help minutes ≤ `supportHours × 60`;
   - only on `learningDays`;
   - every selected subject at least once a week;
   - 15–60 min per task (from predicted minutes), at most 5 tasks a day;
   - hard subjects at the child's best time of day when the family uses set times;
   - parent-edited tasks are fixed and use up time first.
6. **Validate.** Every topic ID exists in `NIOSSyllabus`, every constraint holds, the result is idempotent (running twice
   gives the same plan). If anything fails, fall back to the current rule-based planner for that week.
7. **Explain.** Produce a small fact sheet (for example: "Maths pace 1.3×, finished 3 of 4 Friday tasks, 2 Science
   chapters marked hard, 94 days to exam"). The Foundation Model turns it into the parent note; numbers come only from
   the fact sheet.

**As built (Phase 2, 15 Dec 2026):**

- `LearnerProfile` (Models/Learning) reads the event log: per-subject completion and pace, minutes finished per
  weekday, usual hour, hard topics. Cold start ends at 10 tasks with a known outcome over 14 days.
- `AdaptivePlanEngine` (Services/Planning) plans from today on. Missed syllabus tasks move forward with the same
  topic. Days are sized to the usual finished minutes × 1.1, never below 40 % of the hours set. Task length = the
  child's share of the hours × their pace, capped at 30 min for subjects finished less than half the time. Parent help
  stays within support hours. Every subject appears weekly. A draft that breaks any `PlanValidator` rule is replaced
  by the rule-based week. Values live in `PlanningConfig.swift`, mirrored in `MLBackend/.../config.py`.
- With **Smart planning** on (Settings → Privacy, on by default), Home re-plans the coming days once a day after cold
  start; profile edits also use the adaptive planner.
- Simulation (`HomeschoolTests/AdaptivePlannerTests.swift`), week 5 Monday plans: steady children 90 % of their
  hours, slow children 61 %, children who skip Fridays get Fridays at 40 % of Monday, fast children get tasks about
  25 % shorter (72 % of hours, as 5 subjects × 1 task a day caps them).
- Fixed 18 Dec 2026 (after Phase 5):
  - The rule planner no longer makes link-less tasks with topic titles once a subject's topics run out (they looked
    family-made and were never rebuilt). It revises a finished topic instead (`taskType` revision, one topic once a
    week), or uses a generic "Review … notes" task when none is finished. Tasks saved that way by older versions are
    recognised (topic title, no link, `isSyllabusGenerated` unset; family tasks always set it to false) and rebuilt.
  - The rule planner keeps parent help within the support hours and never plans more tasks than fit a day at 5
    minutes each, so it now passes every `PlanValidator` rule. The golden Grade 10 week changed on purpose: with one
    hour of help, the fifth subject of each day gets none.
  - The adaptive planner covers a subject with no topics left (as revision) before the exam share and spare time
    fill the days.
  - Task order: each coming day lists harder new work first (lowest chance of finishing plus share rated hard) and
    revision last. When the family set a start time for the day, the easiest tasks go first so the hardest starts as
    near as possible to the hour the child usually finishes tasks. Home now shows tasks in the day's order (each
    subject keeps its colour). Reminders are unchanged: they only fire for tasks with a time the family set.

**As built (Phase 5, 18 Dec 2026):**

- `WeekActivity.taskType` (`TaskType`: new, revision, practice; nil in older plans means new) is logged on every
  event as `taskType` (added to `learning_event.schema.json`). Practice (past papers) is defined but never planned
  until a verified NIOS question bank exists.
- `LearnerProfile` also keeps, per finished topic, the day it was last done and how often (`topicReviews`), and
  weighted rewards per task type and length bucket (`arms`): 1 finished, 0.5 finished but hard, 0 undone.
- `RevisionSchedule`: a finished topic is due 2, 7, then every 21 days after it was last done, half that for topics
  marked hard. Revision weight `w = 1 / (1 + e^(0.1 × (daysUntilExam − 60)))`, share = min(w, 0.7), none without an
  exam date or once the exam has started.
- `AdaptivePlanEngine`, after the usual slots are chosen:
  - near the exam, each coming day turns `share × its slots` into revision of due topics (hard first, then the
    longest waiting). Each day gets its own quota; a first version applied the share to all remaining slots from
    the earliest day, which made each next day almost all revision once re-planned every morning;
  - children who finish at least 75 % of their tasks get short revision (up to 20 min) in a day's spare time, at most
    one task over the usual five a day; slow children get none;
  - a subject whose topics have all been planned or finished still appears each week, as revision (this fixed a
    `subjectMissing` gap that only showed in runs longer than five weeks);
  - a missed revision stays on its day (an outcome to learn from); the topic comes back when due again;
  - revision is never more than 70 % of the week; revision tasks are at most 30 min.
- `TaskBandit` (stage C): Thompson sampling, Beta(1, 1) per arm, seeded by week, day and subject so re-planning is
  stable. It answers two small questions: shorten a task by one 15-minute bucket (only when the shorter arm's draw
  beats the current one by 0.1), and whether the odd revision slot of a day goes to revision.
- `PlanValidator`: `repeatedTopic` allows revision of a finished topic; new rules `revisionOfUnfinishedTopic` and
  `tooMuchRevision` (over 70 % for both the whole week and the tasks still to do); `outOfSyllabusOrder` judges new
  work only.
- App: a "Revision" label on Home and the week planner, "Subject · Revision" and a one-line revision intro on the task
  page, and the "why this plan" note says how many revision tasks are coming and why. Checked in the simulator.
- Simulation (`RevisionPlannerTests`, 4 child types × 6 profiles × 14 weeks, exam 16 weeks after the start): no rule
  broken, re-planning stable, no week above 70 % revision. Mean revision share by week:
  0.00 0.00 0.08 0.11 0.17 0.33 0.44 0.57 0.62 0.62 0.60 0.61 0.62 0.58 (weeks 1–2 are cold start). Without an exam
  (1,000-week run): revision is 15 % of fast children's tasks, 11 % steady, 6 % Friday-skippers, under 1 % slow.
  Fast children's week-5 Monday rose from 72 % to 75 % of their hours (spare revision is short and capped at one
  extra task a day).
- Retrained 18 Dec 2026 with revision: `simulate.py` plans revision of finished topics (a share per child, rising
  near the exam; revision is a little easier and 20 % quicker) and adds a sixth kind of child who avoids one subject
  almost entirely. The model has a 14th input, `isRevision` (Swift `LearnerFeatures`, Python `FEATURE_NAMES`, shared
  fixture updated). 272,521 rows, 52,838 of them revision. Held-out children, profile → model: AUC 0.700 → 0.756,
  F1 0.791 → 0.814, log loss 0.602 → 0.543, time error 5.24 → 4.71 min (profile still better for time under 10
  tasks: 6.50 vs 6.75, as before). The model now rates an avoided subject unlikely and revision likelier and quicker
  (`LearnerPredictorTests`). PYQ practice still needs the verified paper bank (open decision 4).

**Task descriptions by age and task (18 Dec 2026 audit).** Tested on this Mac's on-device model, the first
instructions passed 5 of 7 topics and asked Grade 10–12 students for crayons and drawing, forced the child's interest
into most guides, and suggested odd activities. Instructions now depend on the age band (`GuideAgeBand`: play for
Levels A–B, hands-on plus a few written lines for Level C, subject-fitting study methods for Grades 10–12) and on the
task (new topic: explore, practise, think back; revision: recall without the book, check against the lesson, explain).
Interests are mentioned only when they fit. Guides for teenagers that mention toys or crayons are rejected. On 26
random topics across all levels (8 revision) all 26 passed; samples for teacher review are in
`Docs/TopicGuide-Samples.md`. The "why this plan" note is no longer reworded by the model (it dropped facts, wrote
numbers as words and guessed the child's pronouns from the name), so the child's name never reaches it.

**For parents: weekly summary, day off, start date (18 Dec 2026).**

- Weekly summary (`WeeklySummary`): on Saturday and Sunday Home shows the week so far, on Monday the week before —
  tasks finished, real time learned, what went well (≥ 75 % of a subject's tasks) and what needs attention (≤ 40 %),
  with one suggestion. Written by the app; one notification on Sunday at 6 pm under Learning alerts.
- Take today off (Home): for a sick day or holiday. Either fit today's tasks into the next learning days where there
  is time (the family's own tasks always move; planner topics that do not fit come back later), or move the whole
  day to another day this week, weekends included (the tasks are pinned there, `WeekActivity.isPinned`, so planners
  keep them). The day is kept off (`WeeklyPlan.daysOff`) and is logged as moves and planner withdrawals, never as
  skipped work, so it does not trigger "skipping" alerts or lower the learner profile. Undo is offered.
- Start date (`Child.startDate`): asked on the last setup page when a child is set up or added (Today, Tomorrow,
  Next Monday, or a date). Nothing is planned before it, so a family joining on a Friday no longer gets a week of
  "missed" Monday–Thursday tasks (which also taught the model wrong habits). Home says when learning starts.
  Children set up before keep planning as before.

**Planning for the most learning (18 Dec 2026 audit).** With children who tire on long days and drop long tasks
(`LearningBenefitTests`, 40 children, weeks 4–6), the smart plan finished more of its tasks (67 % vs 57 %) but 22 %
less real study time than the usual plan: days were sized to what the child usually finishes × 1.1, so they kept
shrinking. Now a day asks 1.4 × what the child usually finishes, and a top-up lengthens new-learning tasks the child
usually finishes (5 minutes at a time, never past the usual plan's even split) while the day has room. Result: 94 %
of the usual plan's study time, 4 % more new topics, 65 % of tasks finished. Fast children's days stay full (95 % of
their hours on week-5 Mondays; before, 75 %).

**Habit alerts for parents (18 Dec 2026).** The app is used by parents only, so what it learns about a child is also
told to the parent, with a suggestion:

- `LearningInsights` (from `LearnerProfile.outcomes`, past days only): a subject left undone on its last 3 planned
  days while other work got done; a weekday whose work is finished at most 25 % of the time over four weeks while
  other days are at least 60 %; a past week at least 30 points below the child's usual completion (5+ tasks); a
  subject rated hard 3 of the last 5 times. Messages speak to the parent ("Ask Maya what feels hard about it, and sit
  together for the next English task") and only mention what Smart planning does once it plans the child.
- Shown on Home (today, at most two, "Got it" hides one for a week) and sent as a local notification at 7 pm, once a
  week at most per alert, with Settings → Notifications → "Learning alerts" (on by default) to turn them off.
- Simulation (`HabitAdaptationTests`): a child who never does English is flagged by the morning after the third
  skipped day; no other subject is flagged; 20 children who finish 90 % of their work get no alert in 4 weeks;
  Friday skipping, a slowdown from week 4 and a subject rated hard are each caught.
- Found and fixed with it: the Core ML model rated the never-done English at 58 % (it was trained on children who
  never avoid a whole subject), so English stayed long. `LearnerPredictor.blend` now trusts the child's own record
  when it holds 5+ weighted outcomes in the subject and the model disagrees by more than 0.25. English then drops to
  15-minute tasks (Mathematics stays 45).
- Also closed: time learned on Progress, its charts and the day's wrap-up now use the "Time it took" answer
  (`WeekActivity.learnedMinutes`: planned × 0.75 / 1.0 / 1.4); completion percentages stay on planned minutes.
  Ratings are logged with `ratedBy: parent` (the app is used by parents only, so no timer or child mode is planned).
  The "why this plan" note now uses the planner's own blended chance (model and profile) for "kept short", and says
  harder tasks sit near the usual hour when the family set start times.

## 5. Foundation Model part

### Task description (the main use)

A `@Generable` struct with the same shape as `ActivityGuide`, so `TaskDetailSheet` needs no layout change:

```swift
@Generable struct TopicGuide {
    @Guide(description: "Short, friendly task title, at most 6 words") var childTitle: String
    @Guide(description: "Two sentences on what the child will do") var overview: String
    @Guide(.count(3)) var steps: [String]        // explore, practise, reflect
    var materials: String
}
```

- **Input:** subject, level, chapter title, topic title, neighbouring topic titles, the child's interests and age band,
  task type (new / revision / PYQ) and minutes. No personal data beyond that.
- **Rules in the instructions:** describe *how to study* the topic; do not state facts, formulas or answers as
  authoritative; point to the NIOS lesson (the topic's `sourceURL`) for content.
- **Cache** by `topicID + level + taskType` (+ interests hash), stored on device, so each topic is generated once.
  Generate ahead of time for the next few days' tasks so the sheet opens instantly.
- **Fallback:** the existing `ActivityGuide.suggested(for:)` when the device has no model, it is still downloading,
  Apple Intelligence is off, or generation fails.
- **Family control:** the parent can regenerate or edit; an edited description is kept and never replaced.

### Other uses (later)

- "Why this plan" note for the parent from the fact sheet (section 4, step 7).
- Parent note → preferences, e.g. "too much maths this week" → `{subject: Mathematics, change: less}`; our code applies it.
- Daily wrap-up line in child-friendly words.

### Platform

- App target stays iOS 18. All Foundation Model code behind `if #available(iOS 26, *)` and
  `SystemLanguageModel.default.availability == .available`.
- Fixed generation options (greedy sampling / low temperature) so the same topic gives a stable description.
- Context is small (about 4K tokens in + out): one topic per request, no history in the prompt.
- Re-check Apple's current documentation for limits and device requirements before building; they may have changed
  since iOS 26.

**As built (Phase 3, 15 Dec 2026):**

- `Services/Language/`: `TopicGuideGenerator` (on-device `SystemLanguageModel`, guided generation into
  `GeneratedTopicGuide`, greedy sampling), `TopicGuide` checks, `GeneratedTextStore` (cache on the device,
  written once per topic + level + interests), `PlanNote` (facts in code, plain text always available).
- Guides only for tasks with a verified topic and no family-written steps. A guide is dropped (built-in text shown)
  unless it has exactly three steps, sensible lengths, no links, names its own topic in the overview and names
  no other topic of the subject. The child's name is never sent. Private Cloud Compute is not used.
- Home writes guides ahead for the next pending tasks; a task page shows "Written on this iPhone for this topic",
  or "Writing a description…" while it is being written.
- "Why this plan" appears on Home's week card once Smart planning has enough history. The model may only reword
  the code's facts; any number not in the facts rejects its wording.
- Checked: on this Mac's on-device model, guides follow the rules and stay on topic after the instructions were
  tightened. Example for Level C "Factors and multiples": title "Factors and Multiples Fun", steps about sharing
  toys or buttons into groups and drawing dot patterns. In the iOS simulator the model reports available but fails
  (a safety component is missing there), and the app correctly keeps the built-in text.

## 6. Data to add (phase 1)

A local, append-only **learning event log** per child (in `LocalArchive`, not `UserDefaults`, so it can grow):

| Event | Recorded when | Fields |
|---|---|---|
| `planned` | planner creates a task | task id, topic id, subject, date, planned minutes, source (rules / adaptive) |
| `completed` / `uncompleted` | tick / untick | time, actual minutes |
| `removed` | remove for day | time, scheduled date |
| `moved` | date changed | old date, new date |
| `minutesEdited` | parent edits duration | old, new |
| `rated` | feedback given | easy / okay / hard, who rated (parent / child) |
| `pyqAttempt` | later | question id, chapter id, correct |

New UI (small, optional, never blocking):

- **Actual time:** at completion, quick chips "less / about right / more" with the planned time preselected, or an
  optional timer in the task sheet. Progress can then credit real time.
- **Difficulty:** easy / okay / hard on the daily wrap-up card for the day's tasks.
- **Exam date:** a date field on the child profile, prefilled for Grade 10/12 from the session, required to enter for
  OBE. Without it, revision mode stays off.
- **Smart planning switch** in settings (on by default after cold start, parent can turn it off), plus a "why this plan"
  row on the week page.
- Privacy: everything stays on the device; `PrivacyInfo.xcprivacy` needs no change while nothing leaves the phone.

**As built (Phase 1, 15 Dec 2026):**

- Events are recorded in one place, `AppState.saveWeek`, by comparing the old and new week, so every screen is
  covered. Changes the planner makes (new week, profile edit) are tagged `cause: .planner`: dropped tasks are logged
  as `withdrawn`, not `removed`, and re-planned tasks as `planned` again. Undoing a removal is logged as `restored`.
- The log lives in `Application Support/Homeschool/LocalData/learningEvents-<child>.json`, with times in RFC 3339 and the
  device's own offset. Removing a child deletes their log.
- Time and difficulty are asked on the shared task page of a completed task ("How did it go?"), on Home and Progress,
  rather than on the daily wrap-up card. Answers are stored on the task too and are cleared if it is marked
  incomplete.
- Since 18 Dec 2026 the same two questions also appear right after a task is ticked on Home or the week page
  (`TaskFeedbackPrompt`), as a small card at the bottom of the screen, to collect more answers. Each tap is saved
  and logged at once; the card closes once both are answered or with "Not now", and never on a timer (VoiceOver).
  It asks only with Smart planning on, only for a task missing an answer, and can be turned off in Settings → Privacy
  ("Ask how it went", on by default). Checked in the simulator: answers reach the log as `timeReported` and `rated`.
- "Exams start" is an optional date on the child's profile for every level. It is not pre-filled for Grade 10/12,
  because NIOS has not published exam dates in the app's calendar data.
- Not done yet: a timer for exact minutes, a `ratedBy` value (the app has no child mode), and Progress still credits
  planned minutes.

## 7. Code structure

```
Homeschool/
├── Models/Learning/
│   ├── LearningEvent.swift           event log types
│   ├── TaskType.swift / TaskArm.swift new, revision, practice; bandit arms
│   └── LearnerProfile.swift          stage A estimators (pure value types, testable)
├── Services/Planning/
│   ├── PlanEngine.swift              protocol: plan coming days for a child
│   ├── RuleBasedPlanEngine.swift     today's generatedActivities, moved here unchanged
│   ├── AdaptivePlanEngine.swift      candidates → score → schedule → validate
│   ├── PlanValidator.swift           constraint checks shared by both engines
│   ├── LearnerFeatures.swift         Core ML inputs (same as MLBackend features.py)
│   ├── LearnerPredictor.swift        Core ML model blended with stage A
│   ├── RevisionSchedule.swift        spaced revision and the exam-driven revision share
│   ├── TaskBandit.swift              Thompson sampling over task type and length
│   └── LearningEventLog.swift        append / read via LocalArchive
├── Resources/LearnerOutcomes.mlmodel exported by MLBackend export_coreml.py
├── Services/Language/
│   ├── TopicGuideGenerator.swift     Foundation Models, availability-gated
│   └── TopicGuideCache.swift
└── State/AppState+Planning.swift     picks the engine, logs events
MLBackend/                            (repo root, Python, not in the app target; see MLBackend/README.md)
├── schema/learning_event.schema.json shared event format
└── src/learnook_ml/                  config, simulate, features, train, export_coreml, evaluate
```

## 8. Phased roadmap

| Phase | Work | Done when |
|---|---|---|
| **0. Refactor** ✅ | Move the current planner behind `PlanEngine`; add `PlanValidator`; unit tests that lock today's behaviour; `MLBackend/` scaffold. | Done 15 Dec 2026: same plans as before (golden tests in `HomeschoolTests/`), 15 tests green. |
| **1. Instrument** 🟡 | Event log, actual-time chips, difficulty rating, exam date, removal / move / edit logging. | Built 15 Dec 2026 (see section 6 notes); waiting on two weeks of real use for a clean event log. |
| **2. Learner model A** ✅ | `LearnerProfile` + `AdaptivePlanEngine` with rules from section 4, behind the settings switch; cold start uses the rule planner for the first 2–3 weeks. | Done 15 Dec 2026: 1,000 simulated weeks, no rule broken, re-planning is stable; see section 4 notes. |
| **3. Foundation Model text** 🟡 | `TopicGuide` generation + cache + fallback in `TaskDetailSheet`; parent "why this plan" note. Can run in parallel with phase 2. | Descriptions for all topics of one level reviewed by a teacher; no invented chapters; fallback works on an iOS 18 device. Built 15 Dec 2026; teacher review on a real Apple Intelligence iPhone still to do. |
| **3b. Storage choice** (requested 15 Dec 2026) | A setting: keep learning data on *this iPhone only* or in *iCloud* (CloudKit private database in the parent's own Apple account, no server of ours). Covers weekly plans, the learning log, feedback and written guides, so a new phone keeps the child's history. Needs the iCloud capability on the Apple developer team. | A child's history appears on a second device signed in to the same Apple account; turning iCloud off keeps a local copy. |
| **4. Synthetic data + Core ML** 🟡 | `MLBackend/.../simulate.py` child archetypes (pace, weekday habits, time of day, drop-off); train GBDT; ship as `.mlmodel`; blend with stage A. | AUC and duration MAE beat stage A on held-out simulated and pilot data. Built 18 Dec 2026: beats stage A on held-out simulated children (see section 3 notes); pilot data still to come. |
| **5. Revision + bandit** 🟡 | Exam-driven `w_revision`, spaced revision, bandit over task types and lengths. PYQ once a verified bank exists. | Revision share rises smoothly toward the exam and stays capped. Built 18 Dec 2026 (see section 4 notes): rises 0.08 → 0.62 in simulation, never above 0.70. PYQ waits for a verified bank. |
| **6. Pilot** 🟡 | Small group of families, adaptive vs rule-based (A/B by child), retrain. | Decision to adopt based on section 9 metrics. Tools built 18 Dec 2026 (see section 9 notes); recruiting families and the pilot itself still to do. |

## 9. How we measure it

**As built (Phase 6 tools, 18 Dec 2026):**

- Settings → Privacy → **Learning pilot** explains what is shared and what never is, the comparison, and how to leave;
  joining needs the parent's explicit agreement (`PilotEnrollment.currentConsentVersion` = 1).
- Each child gets a random pilot ID and an arm, smart plan or usual plan, balanced within the family (a coin toss when
  level). Children added later join too. A child on the usual plan gets the rule-based planner (no daily re-plan,
  no plan note) even with Smart planning on, and the rest of the current week is re-planned by the rules on joining.
  "How did it go?" is asked in both arms. The family sees each child's arm.
- No server and nothing automatic: the family makes a file (`PilotExport`) and sends it themselves through the share
  sheet, for example by email. It holds per child the pilot ID, arm, level, hours, help hours, learning days,
  subjects, days to the exam and the learning log with the child ID replaced; never names, dates of birth,
  interests, account details or anything typed. Leaving resets consent and deletes pilot files left on the phone.
- `PrivacyInfo.xcprivacy` now declares Product Interaction, not linked to identity, no tracking, for analytics. **The
  App Store Connect privacy answers must say the same before release.**
- `MLBackend/src/learnook_ml/pilot.py` reads the files and compares the arms: planned minutes finished, carry-over
  rate, removals per week, subject coverage, new topics per week, on track for the exam. Children with under 14
  pilot days or with Smart planning off are left out of the comparison.
- Checked in the simulator: consent, joining, the file (no name, email or app child ID; read by `pilot.py`) and
  leaving.
- Still to decide or do: where families send files (an address the team reads), how many families and for how
  long (a few dozen children for at least 4–6 weeks before reading anything into the differences), and retraining
  the outcome model on pilot logs.

- Completion prediction: AUC, F1.
- Duration prediction: mean absolute error in minutes (needs phase 1 actual time).
- Plan quality: share of planned minutes completed, carry-over rate, removals per week, subject coverage.
- Pace: projected vs actual syllabus finish before the exam.
- Language part: teacher review sample (accuracy, age-appropriateness), fallback rate, generation time.
- Baseline: current rule-based planner on the same children.

## 10. Enhancements beyond the proposal

The proposal PDF is the starting idea. These extend it; each names the phase it fits.

### Already in this plan, not in the PDF

- Spaced revision intervals for completed topics, shorter for weak chapters (section 4).
- Logging removals, moves and parent minute edits as learning signals (section 6).
- Pacing check against the exam date that tells the parent instead of overloading the child (section 4).
- Foundation Model limited to wording, so scheduling stays exact and testable (section 1).

### Learning the child better

| Idea | What it does | Phase |
|---|---|---|
| **Topic mastery score** | Each topic gets a 0–1 mastery estimate (a light version of knowledge tracing) from completion, rating, overrun and later PYQ results. It decays over time without revision. Drives revision and a "weak chapters" view. | 2 → 5 |
| **Confidence check** | After a topic: "Could you explain this to someone?" yes / a bit / not yet. One tap, a cheaper and kinder signal than a quiz. | 1 |
| **Day check-in** | Optional morning "How's today?" (full energy / normal / light day). A light day trims that day to the most important tasks and moves the rest. | 2 |
| **Trend detection** | Notices a falling completion trend over 1–2 weeks (possible burnout) or a rising one. Plans a lighter week or adds a gentle stretch, and tells the parent why. | 2 |
| **Gradual stretch** | When a child keeps finishing everything, raise the daily load a little (about 5–10 %) instead of jumping to the full `hoursPerDay`. | 2 |
| **Age-aware task shape** | Level A/B get short tasks (10–20 min) with breaks; Grade 10/12 get longer focused blocks. Long tasks are split into chunks with a break between them. | 2 |

### Planning smarter

| Idea | What it does | Phase |
|---|---|---|
| **Rolling re-plan** | Re-plans the remaining days every day, not once a week, so a missed Tuesday is absorbed by Wed–Fri automatically. | 2 |
| **Family-level parent time** | `supportHours` is per child, but the parent is shared. With siblings, help minutes across all children on a day must fit the parent's real time. The planner staggers help-heavy tasks between siblings. | 2 |
| **Day order within a day** | Hard or new topics at the child's best hour, lighter or revision tasks later; mix subjects instead of two heavy ones back to back. | 2 |
| **Interleaving** | Revision of an older chapter alongside new topics in the same subject, which helps long-term retention. | 5 |
| **Goals** | The parent sets a target ("finish Science by March"); pacing uses it as well as the exam date. | 2 |
| **One-tap disruptions** | "Sick day", "Holiday this week", "Field trip": the planner moves work forward without the parent editing each task. A booked Gather event on a learning day lowers that day's capacity automatically. | 2 |

### Foundation Model, used more

| Idea | What it does | Phase |
|---|---|---|
| **Interest-based framing** | Steps use the child's interests ("fractions with cricket scores") while the topic stays the verified one. | 3 |
| **"Why this task?" chip** | One line on each task from the fact sheet: "Revision: you found this hard last week." | 3 |
| **Weekly parent summary** | Sunday note: what went well, what slipped, what next week changes. Numbers come from code; the model only words it. | 3 |
| **Parent chat to plan** | "Lighter Fridays", "more English" in plain words → structured preferences → applied by code (extends 13.3). | 3 |
| **Child mode wording** | Simple titles and steps for the child's own view, with reading level by age. | 3 |

### Making the model better over time (still private)

- Ship updated **population priors** (pace, completion by level and subject) in app updates, learned from the pilot.
  New children then start from better defaults. No child data leaves the device.
- Later, only with explicit opt-in: anonymous aggregate stats to improve priors. This needs a privacy manifest update
  and a parent consent screen, so it is not part of the first release.

## 11. Open decisions

1. **Actual time:** quick chips at completion (low effort, rough) or a timer (precise, easy to forget)? Recommend chips
   first, timer optional.
2. **Exam date source** for Grade 10/12: hard-code expected exam weeks next to `ExamCalendar`, or always ask the parent?
3. **Who rates difficulty:** parent, child, or both with a child-facing emoji row?
4. **PYQ bank:** who sources and verifies NIOS papers and maps questions to chapters? Until then, revision uses
   completion and ratings only.
5. **Description scope:** study-method only (recommended, safer) or allow the model to explain topic content too?
6. **Raise the minimum iOS** to 26 later, or keep iOS 18 with the language features gated (recommended for now)?
7. **Which enhancements from section 10** go in the first adaptive release? Recommended: rolling re-plan, family-level
   parent time, confidence check, age-aware task shape, one-tap disruptions and the "why this task?" chip. They are
   cheap and families notice them most.
