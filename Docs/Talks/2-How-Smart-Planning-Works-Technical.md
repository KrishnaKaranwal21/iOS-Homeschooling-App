# How Smart Planning works — technical deep dive

*A talk script for technical colleagues. About 20–25 minutes. Lines in **bold** are what you say; italics are stage
notes; `code` names point at the source on branch `ml-model`. All numbers are from 18 Dec 2026.*

---

## 1. Architecture in one slide (2 minutes)

*Draw: event log → learner profile → Core ML predictor → adaptive planner → validator → week. Side box: Foundation
Model → task descriptions only.*

**It is a hybrid, and the split is deliberate.**

- **Our own code decides everything that must be exact:** which topics, how many tasks, how long, which day.
- **Apple's on-device Foundation Model only writes words:** the task descriptions. It never picks topics, days or
  minutes, so scheduling stays deterministic and unit-testable.
- **The rule-based planner** (`RuleBasedPlanEngine`) is the cold-start default and the fallback for anything that
  fails validation.

**Everything runs on the device.** No backend, no cloud model (we deliberately do not use Private Cloud Compute),
and the child's name is never given to any model.

Key types: `PlanEngine` protocol, `AdaptivePlanEngine`, `RuleBasedPlanEngine`, `PlanValidator`, `LearnerProfile`,
`LearnerPredictor`, `TaskBandit`, `RevisionSchedule`, `LearningInsights`.

---

## 2. Data: the learning event log (2 minutes)

**Every change to a week is diffed into events** in one place, `AppState.saveWeek(_:for:cause:)` via
`LearningEvent.changes(from:to:cause:)`.

- Kinds: `planned, completed, uncompleted, removed, withdrawn, restored, moved, minutesEdited, timeReported, rated`.
- **Cause matters:** a task the family removes is `removed` (a signal); one the planner drops is `withdrawn` (no
  signal). A day off is logged as moves and withdrawals, so it never reads as skipping.
- Extra fields: `taskType` (new / revision / practice), `ratedBy` (always parent — the app is parent-only),
  `actualEstimate` (Quicker / About right / Took longer).
- One JSON file per child via `LocalArchive`, RFC 3339 times with local offset. The shared contract is
  `MLBackend/schema/learning_event.schema.json`, checked by a Swift test against the real encoder.

**Feedback volume** comes from the "How did it go?" prompt shown right after a tick (`TaskFeedbackPrompt`).

---

## 3. Stage A: the learner profile (3 minutes)

`LearnerProfile` replays the log into per-task state, then into small Bayesian estimators. **Evidence decays with a
21-day half-life.**

- **Completion per subject:** Beta-style estimate shrunk toward the child's overall rate (prior weight 2).
- **Pace per subject:** weighted mean of log(time taken ÷ planned), shrunk toward 1; the quick answers map to
  0.75 / 1.0 / 1.4.
- **Capacity per weekday:** weighted finished minutes, shrunk toward the parent's hours with one day of prior.
- **Also:** recent 7-day completion, weekday finish share, share rated hard, preferred hour, hard topics, per-topic
  review history (for spaced revision), per-arm rewards (for the bandit), and raw outcomes (for habit alerts).
- **Cold start:** the adaptive planner only takes over after **10 resolved tasks over 14 days**.

**A standard-library Python port** (`learner_profile.py`) computes the same profile for training; both are checked
against one shared fixture to 1e-9.

---

## 4. Stage B: the Core ML outcome model (4 minutes)

**Two gradient-boosted tree heads:** P(task finished) and log(time taken ÷ planned).

- **Training data:** `simulate.py` generates 1,500 synthetic children × 8 weeks with hidden traits — subject affinity
  and pace, stamina, patience with long tasks, weekday habits, days off, preferred hour, exam boost, parent help,
  and six archetypes including one who fades out and one who avoids a whole subject. Weeks include revision tasks.
  `features.py` turns that into **272,521 rows** (52,838 revision), each using only what the app knew that morning.
- **14 inputs** (`FEATURE_NAMES` / `LearnerFeatures.names`): planned and help minutes, weekday, tasks and minutes that
  day, subject completion, overall and recent completion, subject pace, weekday finish share, subject hard share,
  resolved tasks, days to exam, isRevision.
- **Model:** scikit-learn `GradientBoosting`, 200 trees, depth 5, learning rate 0.05. Split **by child** (SHA-256 of
  the ID, 20 % held out) so no child leaks across.
- **Export:** coremltools' sklearn converter doesn't support sklearn 1.10, so `export_coreml.py` writes the trees
  into a Core ML `TreeEnsembleRegressor` pipeline by hand and checks parity on held-out rows — **max difference
  2.2e-16**. 432 KB, CPU only, answers cached.

**Results on 306 held-out simulated children (profile alone → model):**

| | Profile | Model |
|---|---|---|
| AUC (finished) | 0.700 | **0.756** |
| F1 at 0.5 | 0.791 | **0.814** |
| Log loss | 0.602 | **0.543** |
| Time-taken error | 5.24 min | **4.71 min** |
| Calibration error (ECE) | 4.2 % | **0.5 %** |

**Blending** (`LearnerPredictor.blend`): completion always from the model; pace from the model only after 10
resolved tasks (the profile is better before that: 6.50 vs 6.75 min). **Safety net:** if the child's own record in a
subject holds ≥ 5 weighted outcomes and the model disagrees by more than 0.25, the record wins. *This caught a real
case — a child who never did English was rated 58 % by an earlier model; after retraining with subject-avoiding
children the model itself gets it right (11 %).*

---

## 5. The adaptive planner (4 minutes)

`AdaptivePlanEngine.draft` re-plans **from today on**, every morning:

1. **Past days** keep their tasks; missed syllabus tasks are carried forward with the same topic and ID.
2. **Day size** = usual finished minutes × **1.4**, floored at 40 % and capped at the parent's hours.
3. **Task length** = (hours ÷ subjects) × predicted pace, 15–60 min; **≤ 30 min if P(finish) < 0.5**.
4. **Slots:** every subject at least once a week, max 5 tasks a day, one per subject a day, help within support
   hours, topics in syllabus order.
5. **Revision** (`RevisionSchedule`): finished topics due after 2 / 7 / 21 days (half for hard topics). Near an exam
   each day converts `min(0.7, 1/(1+e^(0.1·(days−60))))` of its slots; children who finish ≥ 75 % get short
   spare-time revision; a subject whose topics have run out still appears as revision.
6. **Top-up:** while a day has room, new-learning tasks the child usually finishes grow 5 minutes at a time, never
   past the usual plan's even split.
7. **Bandit** (`TaskBandit`): Thompson sampling, Beta(1,1) per (task type, 15-min bucket), reward 1 / 0.5 (finished
   but hard) / 0. Seeded by week, day and subject so re-planning is stable. It may shorten a task by one bucket (if
   the shorter arm's draw wins by > 0.1) and settles the odd revision slot.
8. **Order:** harder new work first, revision last; with a start time, the hardest task lands near the usual hour.
9. **Validate** (`PlanValidator`): unknown topic, off-learning-day, over daily time, over support time, missing
   subject, out of syllabus order, repeated topic, unfinished-topic revision, too much revision, family task changed.
   **Any violation → the rule-based week.**

**Family edits always win** — completed, edited, pinned (moved-day) tasks are never rebuilt.

---

## 6. The audit and why the planner changed (2 minutes)

*This is the most interesting slide.*

**We built a benchmark with children who respond to the plan** — they tire after a long day and drop tasks that run
long for them (`LearningBenefitTests`, 40 children, weeks 4–6).

**The first version looked good on completion but was worse where it matters:**

| | Usual plan | Smart plan v1 (×1.1) | Smart plan now (×1.4 + top-up) |
|---|---|---|---|
| Share of tasks finished | 57 % | 67 % | **65 %** |
| Real study time (vs usual) | 100 % | 78 % | **94 %** |
| New topics finished (vs usual) | 100 % | 100 % | **104 %** |

**Cause:** sizing days at 1.1 × what was finished made them shrink every week — plan less, finish less, plan less.
**Lesson:** optimise for learning done, not for ticks; and measure real time and topics, not planned minutes (a
quick child's longer planned task is still one topic).

---

## 7. The Foundation Model layer (2 minutes)

- **Guides** (`TopicGuideGenerator`): `SystemLanguageModel` on device, **guided generation** into a typed
  `@Generable` struct, greedy sampling, 500-token cap. Instructions vary by **age band** (play for Levels A–B,
  hands-on plus writing for Level C, subject-fitting study methods for Grades 10–12) and **task** (new: explore →
  practise → reflect; revision: recall → check against the lesson → explain).
- **Checks** (`TopicGuide.checked`): exactly 3 steps, lengths, no links, names its own topic, mentions no other topic
  of the subject, no toys or crayons for teens. Failures fall back to built-in text.
- **Measured on this Mac's on-device model** with the app's exact prompts: old instructions 5/7 passed and suggested
  crayons to Grade 12; new instructions **26/26 passed** across all levels. Samples for teacher review:
  `Docs/TopicGuide-Samples.md`.
- **Plan note:** we removed model rewording. In testing the model dropped facts, wrote numbers as words (bypassing our
  number check) and guessed the child's pronoun from the name. The note is now exact app text.

---

## 8. Parent-facing intelligence (1 minute)

- `LearningInsights`: subject skipped on its last 3 planned days while other work got done; a weekday finished
  ≤ 25 % over 4 weeks; a week ≥ 30 points below usual; a subject rated hard 3 of the last 5. **Caught on day 4, zero
  false alarms over 20 well-behaved simulated children.** 7 pm notification, at most weekly per alert.
- `WeeklySummary` (weekend and Monday), day off (shift later days by one, optionally onto a free day; or move whole day; pinned tasks), start date at setup.

---

## 9. Quality and testing (1 minute)

- **76 Swift tests, 13 Python tests.** Highlights: golden tests locking the rule planner; 1,000 simulated weeks with
  no rule broken and same-day re-planning stable; revision share rising 0.08 → 0.64 and never above 0.70 over a
  14-week exam run; Swift/Python feature parity to 1e-9; the learning-benefit benchmark; habit detection.

---

## 10. Limits and next steps (2 minutes)

*Say this plainly.*

- **All model numbers come from simulated children whose behaviour we wrote.** The model partly rediscovers our own
  assumptions. Real data is the true test.
- **Next:** a small consented pilot (tools exist: per-child A/B arms, anonymised export the family sends,
  `pilot.py` comparing arms on completion, carry-over, removals, coverage, pace vs exam) — currently on hold;
  retrain on pilot logs; teacher review of the descriptions on an Apple Intelligence iPhone; a verified NIOS
  past-paper bank before any practice tasks.
- **Not planned:** sending data to a server or iCloud (on hold by decision); generating questions with the model.

**Summary: a small, explainable on-device model and a rule-checked planner do the deciding; Apple's model only does
the wording; and we have tests that check the plan helps children learn, not just tick boxes.**

*Questions.*

---

### Likely technical questions

- **"Why not let the LLM plan?"** Exactness and testability. Plans must respect syllabus order, hours and family
  edits; a validator plus deterministic code gives us that, and the fallback is always safe.
- **"Why gradient-boosted trees?"** Small tabular data, fast on CPU, easy to export exactly to Core ML, and well
  calibrated here.
- **"How do you avoid plan churn?"** Re-planning is idempotent (tested), the bandit is seeded per week/day/subject,
  and IDs are reused.
- **"How do you retrain?"** `MLBackend` pipeline: simulate → features → train (~1.5 min) → evaluate →
  `export_coreml --install`; pilot files plug in at the features step.
