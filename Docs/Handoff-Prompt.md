# Handoff: Learnook adaptive planner (hybrid model)

You are taking over an iOS project mid-way. Read this whole message before changing anything, then read
`Docs/AdaptivePlanner-HybridPlan.md` in the repository, which is the full plan with "As built" notes for each phase.

## 1. The project

- **App:** Learnook, a SwiftUI iOS app for families homeschooling with NIOS (India's National Institute of Open
  Schooling). Levels: OBE Level A, B, C, Grade 10 (Secondary), Grade 12 (Senior Secondary).
- **Repository:** `https://github.com/KrishnaKaranwal21/iOS-Homeschooling-App`
- **Branch for this work:** `ml-model`, created from `app2.0`. `main` is the default branch. Do all work on
  `ml-model` (or a branch from it) and do not merge into `main` or `app2.0` unless the owner asks.
- **Toolchain:** Xcode 27, iOS 27 SDK. Deployment target stays **iOS 18.0**. Swift 5 language mode with
  `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and approachable concurrency.
- **Project file:** uses folder-synchronised groups, so new files under `Homeschool/` or `HomeschoolTests/` are
  picked up automatically. Nothing to register in the project file.
- **Storage today:** everything on the device. Weekly plans and children in `UserDefaults` (via `AppState`);
  larger data in `Application Support/Homeschool/LocalData` via `LocalArchive`. **No backend server yet**: sign-in
  is a local prototype, and Community, Chats and Gather show sample data (`Services/Sample/MockData.swift`). The
  owner has decided to add a Supabase backend (section 6, item 1).

## 2. The goal

The PDF proposal ("Adaptive Learning Plan Recommender ML Model Proposal", section 13) proposed a **hybrid**:

- **Our own model** learns each child's pattern (how fast they learn each subject, how much they really finish
  in a day, which weekdays they skip, when they work, which topics feel hard) and decides **which topics, how many
  tasks, how long, and on which day** for the coming days.
- **Apple's on-device Foundation Model** (iOS 26+) only writes **words**: task descriptions, a child-friendly
  title, and the parent's "why this plan" note. It never picks topics, days or minutes.
- The old rule-based planner stays as the cold-start default and the fallback.

Key decision already made: unlike the PDF's 13.2, the Foundation Model does **not** draft the plan. Our code does
all scheduling, so it stays exact and testable.

## 3. Rules you must follow

1. **No Claude attribution.** Never add `Co-Authored-By: Claude ...` or "Generated with Claude Code" to commits or
   PRs. The owner asked for this explicitly.
2. **Commit as the owner only** (git is already set to `KrishnaKaranwal21`). No Claude name anywhere in the repo.
3. **Never commit** this handoff file (`Docs/Handoff-Prompt.md`),
   `Homeschool.xcodeproj/project.xcworkspace/xcuserdata/.../UserInterfaceState.xcuserstate` (personal Xcode state)
   or `.DS_Store`. Stage files by name, never `git add -A`.
4. Commit and push only when the owner asks. They usually ask at the end of each phase.
5. **Privacy:** today children's data stays on the device. The owner has decided learning data will move to
   Supabase (section 6, item 1); until that is built and the privacy texts are updated, nothing leaves the phone.
   Never send the child's name to any model (Apple's or ours), and keep names out of any data used for training. Do not use Apple's Private Cloud Compute model. Update
   `PrivacyInfo.xcprivacy` if you add anything that needs it.
6. **Never invent syllabus content.** Topics come only from `Homeschool/Resources/NIOSSyllabus.json` (2,809 verified
   topics). Subjects with `coverage == "sourceOnly"` have no verified topics and must keep generic tasks.
7. **Family edits win.** Completed tasks and anything the family wrote (steps, notes, time, reminder) are never
   changed by a planner. `WeekActivity.isAutoPlanned` decides what a planner may rebuild.
8. **Project conventions (README):** one primary type per file; `AppState` stored properties live only in
   `State/AppState.swift`, behaviour in `AppState+Area.swift`; `///` documents purpose, `//` only for a "why";
   views never touch `UserDefaults` directly. Write UI copy in plain, warm English.
9. Every planner change must keep the tests green, especially the golden tests that lock the rule-based planner.

## 4. How to run things

```bash
xcodebuild test -project Homeschool.xcodeproj -scheme Homeschool -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO
```

```bash
cd MLBackend && python3 -m unittest discover -s tests
```

Rebuild the outcome model (venv at `MLBackend/.venv`, Python 3.12, git-ignored; numpy, scikit-learn 1.10,
coremltools 9.0):

```bash
cd MLBackend
source .venv/bin/activate
export PYTHONPATH=src
python -m learnook_ml.simulate          # 1,500 children × 8 weeks
python -m learnook_ml.features          # about 270,000 rows
python -m learnook_ml.train             # about 1.5 minutes
python -m learnook_ml.evaluate
python -m learnook_ml.export_coreml --install
```

If `learner_profile.py` or `features.py` changes, run `python3 tests/make_learner_fixture.py` and update the Swift
side to match (`LearnerPredictorTests` reads the same fixture).

- 98 Swift tests (about 100 s; the simulations take most of it) and 13 Python tests as of 18 Dec 2026.
- Sign-in in the simulator is a local prototype: any test email (use `@example.com`) plus the demo code defined in
  `Features/Auth/VerifyCodeView.swift`. No real account is involved.
- The Foundation Model **fails in the iOS simulator** (it reports available, then a safety component is missing).
  The app correctly falls back. Real output needs an Apple Intelligence iPhone (15 Pro or later, iOS 26+), or a quick
  macOS command-line test with `import FoundationModels`, which works on this Mac.

## 5. What is done (Phases 0–6, all on `ml-model`)

### Phase 0: refactor (commit `b60cb4d`)
- `Services/Planning/PlanEngine.swift`: `PlanEngine` protocol + `PlanRequest` (child, days, week, kept, reusing,
  completedTopicIDs).
- `Services/Planning/RuleBasedPlanEngine.swift`: the original planner moved unchanged.
- `WeeklyPlan.firstWeek / reconciled / homeWeek` take an `engine:` (default rule-based).
- `Services/Planning/PlanValidator.swift`: rules every plan must keep: `unknownTopic`, `offLearningDay`,
  `overDailyTime`, `overSupportTime` (only help the planner added counts), `subjectMissing`, `outOfSyllabusOrder`,
  `repeatedTopic`, `familyTaskChanged`.
- `HomeschoolTests` target restored. It was deliberately removed earlier in commit `8239ccd`; the shared scheme still
  pointed to it, so it was recreated with the same IDs. `PlannerGolden.swift` locks the rule planner's output for 5
  scenarios.
- `MLBackend/`: Python project (`pyproject.toml`, `config.py` mirroring `PlanningConfig.swift`, event schema,
  placeholder modules for Phase 4).

### Phase 1: data (commit `5268fa5`)
- `Models/Learning/LearningEvent.swift`: event kinds `planned, completed, uncompleted, removed, withdrawn,
  restored, moved, minutesEdited, timeReported, rated`. `LearningEvent.changes(from:to:cause:)` compares an old and
  new week. `PlanChangeCause.family` vs `.planner`: a task the planner drops is `withdrawn`, not `removed`.
- `Services/Planning/LearningEventLog.swift`: one JSON file per child via `LocalArchive`, RFC 3339 times with the
  local offset; undoing a removal becomes `restored`. Removing a child deletes the log.
- All logging happens in one place: `AppState.saveWeek(_:for:cause:)` and `saveArchivedWeek`.
- Task page (`Features/TaskDetail/TaskDetailSheet.swift`) has "How did it go?" for completed tasks: time taken
  (Quicker / About right / Took longer) and difficulty (Easy / Okay / Hard). Stored on `WeekActivity.timeTaken /
  difficulty`, cleared if the task is undone. Wired on Home and Progress.
- `Child.examDate` (optional, "Exams start" on the child's profile, every level, not pre-filled) and
  `daysUntilExam`.
- `MLBackend/schema/learning_event.schema.json` is the shared contract; a Swift test checks the real encoder
  against it.

### Phase 2: our model, stage A (commit `9d0dc20`)
- `Models/Learning/LearnerProfile.swift`: reads the log. Per subject: completion (Beta prior shrunk to the child's
  overall rate) and pace (time taken ÷ planned, log-space, shrunk to 1). Per weekday: minutes really finished
  (shrunk to the hours set). Usual hour, hard topics. Evidence fades with a 21-day half-life. Cold start until
  10 resolved tasks over 14 days (`hasEnoughHistory`).
- `Services/Planning/AdaptivePlanEngine.swift`: plans from today on:
  - past days keep their tasks, but missed syllabus tasks move forward with the same topic and ID;
  - day size = usual finished minutes × 1.1, never below 40 % of the hours set, never above them;
  - task length = (hours ÷ subjects) × pace, 15–60 min, capped at 30 min when completion < 0.5;
  - at most 5 tasks a day and one per subject a day; every subject at least once a week;
  - parent help stays within `supportHours`;
  - topics assigned in syllabus order through the week;
  - any draft that breaks a `PlanValidator` rule falls back to the rule-based week.
- `Services/Planning/PlanningConfig.swift` holds the constants (mirrored in `MLBackend/src/learnook_ml/config.py`).
- `AppPreferences.smartPlanning` (Settings → Privacy, on by default). `AppState.prepareHomeWeek` re-plans the coming
  days once a day (`WeeklyPlan.replannedOn`), only after cold start. Tasks planned by the model have
  `isPlannedByModel` and are logged with `source: adaptive`.
- `HomeschoolTests/AdaptivePlannerTests.swift`: simulation of 4 child types × 50 profiles × 5 weeks = 1,000 weeks,
  re-planned every morning like the app. No rule broken, re-planning is stable. Week-5 Monday loads (share of
  hours): steady 90 %, slow 61 %, Friday-skippers' Fridays 40 % of Monday, fast children's tasks about 25 % shorter.

### Phase 3: Foundation Model wording (commit `d0fde35`)
- `Services/Language/TopicGuideGenerator.swift`: `SystemLanguageModel` (on-device only), guided generation into
  `@Generable nonisolated struct GeneratedTopicGuide` (childTitle, overview, 3 steps, materials), greedy sampling,
  all behind `#available(iOS 26.0, *)`.
- `Services/Language/TopicGuide.swift`: `TopicGuideRequest` (built only for tasks with a verified topic and no
  family steps; carries subject, level, chapter, next topics, age band, interests; never the name) and
  `TopicGuide.checked` (exactly 3 steps, lengths, no links, names its own topic, no other topic of the subject).
- `Services/Language/GeneratedTextStore.swift`: cache on the device, one guide per topic + level + interests,
  failures not retried in the same launch. Home writes guides ahead for the next 8 pending tasks; task pages show
  "Written on this iPhone for this topic" or the built-in `ActivityGuide` text.
- `Services/Language/PlanNote.swift`: "why this plan" facts computed in code (lighter days, slower/quicker subjects,
  short tasks, days to exam), shown on Home's week card after cold start. The model may only reword it; any number not
  in the facts rejects its wording.
- Tested on the Mac's on-device model: after tightening the instructions, guides stay on topic (for example "Factors
  and Multiples Fun" for Level C maths). **Still to do:** teacher review of guides on a real Apple Intelligence
  iPhone.

### Phase 4: synthetic data and the Core ML model, stage B (commits `8deefad`, `ce11086`; pushed to `origin/ml-model`)
- `MLBackend/src/learnook_ml/`:
  - `syllabus.py` loads `NIOSSyllabus.json` (planning topics only, real topic IDs).
  - `learner_profile.py` is a standard-library port of `LearnerProfile` (event replay + weighting), so Python and
    Swift compute the same profile.
  - `simulate.py`: 5 archetypes with hidden traits + a rule-planner port; writes `data/sim/events.jsonl` in the
    schema format (time zone +05:30, starts Monday 2027-01-04).
  - `features.py`: the **13-input feature contract** (`FEATURE_NAMES`): plannedMinutes, helpMinutes, weekday
    (0 = Mon), dayTasks, dayMinutes, subjectCompletion, overallCompletion, recentCompletion (last 7 days),
    subjectPace, weekdayFinishShare, subjectHardShare, resolvedTasks, daysUntilExam (365 = no exam date, clamped
    0–365, counted from the task's day). Profile taken from events before midnight of the task's day. Labels:
    completed, and pace from the "time taken" answer (0.75 / 1.0 / 1.4).
  - `train.py`: scikit-learn gradient-boosted trees (classifier for P(finished), regressor for log pace), split by
    child (SHA-256 of the child ID, 20 % held out). XGBoost was dropped (needs libomp on this Mac).
  - `evaluate.py`: model vs stage A by history band.
  - `export_coreml.py`: hand-written tree → Core ML `TreeEnsembleRegressor` pipeline (coremltools' own sklearn
    converter does not support sklearn 1.10). Outputs `completionProbability`, `logPace`. Parity check on 500
    held-out rows (max difference 1e-16). `--install` copies to `Homeschool/Resources/LearnerOutcomes.mlmodel`.
  - Tests: `tests/fixtures/learner_features.json` (83 events, 7 queries) is the shared Swift/Python parity fixture.
- App side:
  - `LearnerProfile` gained `recentCompletion`, `weekdayFinishShare(on:)`, `hardShare(subject:)`.
  - `Services/Planning/LearnerFeatures.swift` builds the 13 inputs; `LearnerPredictor.swift` loads the model (CPU
    only), caches answers and blends with stage A: completion always from the model; pace from the model only once
    the child has `minimumResolvedTasks` resolved tasks (stage A pace is better below 10).
  - `AdaptivePlanEngine` asks the predictor per subject and day: length = base × pace, capped at 30 min when
    completion < 0.5. If the model fails to load it uses stage A.
  - `HomeschoolTests/LearnerPredictorTests.swift`: Swift features match the Python fixture (1e-9), the bundled model
    loads and answers sensibly, stage A timing during cold start.
- Results on 330 held-out simulated children (stage A → model): AUC 0.696 → 0.753, F1 0.769 → 0.792, log loss
  0.621 → 0.560, time-taken MAE 5.52 → 5.08 min. Plans change only a little; the main effect is fewer short tasks
  for slow children.
- **Caveat:** all of this is on simulated data. Real pilot data is the true test, and the model has not been watched
  in the running app yet. Retrain once real (consented) logs exist.

### Phase 5: revision and the bandit (commit `1d613f6`)
- `WeekActivity.taskType` (`TaskType`: new / revision / practice), logged as `taskType` (schema updated).
- `RevisionSchedule`: finished topics due after 2, 7, then 21 days (half for topics marked hard); revision share
  `min(0.7, 1 / (1 + e^(0.1 × (daysUntilExam − 60))))`, none without an exam date.
- `AdaptivePlanEngine`: each coming day gets its own revision quota near the exam; children finishing ≥ 75 % get
  short spare-time revision; a subject with no topics left still appears weekly as revision.
- `TaskBandit`: Thompson sampling Beta(1,1) per (type, 15-min length bucket), seeded by week/day/subject; may shorten a
  task by one bucket and settles the odd revision slot. Validator allows revision of finished topics
  (`revisionOfUnfinishedTopic`, `tooMuchRevision` added; syllabus order judged on new work only).
- "Revision" label on Home, the week planner and the task page. Practice (past papers) is never planned until a
  verified NIOS paper bank exists.

### Planner gaps fixed (commit `079b198`)
- Rule planner: no more link-less topic-title tasks once topics run out (revision instead, or a generic review
  task); old ones are recognised and rebuilt. It keeps help within support hours and never overfills a day. The
  golden Grade 10 week changed on purpose (fifth subject gets no help with one hour of support).
- Each coming day lists harder new work first and revision last; with a start time, the hardest task starts near
  the child's usual hour. Home shows tasks in the day's order.

### "How did it go?" after ticking (commit `83a52f8`)
- `TaskFeedbackPrompt` on Home and the week page right after a tick (same chips as the task page, shared
  `FeedbackChoiceRow`). Only with Smart planning on (or in the pilot) and for tasks missing an answer; Settings →
  Privacy → "Ask how it went" turns it off.

### Phase 6: pilot tools (commit `326888c`) — pilot ON HOLD, see below
- Settings → Privacy → Learning pilot: consent, A/B arm per child, anonymised file the family shares themselves (no
  server), `MLBackend/src/learnook_ml/pilot.py` to compare arms. Privacy manifest declares product interaction data.

### Habit alerts for parents (commit `f5ae183`)
- The app is used by **parents only**; children never use it directly. All wording speaks to the parent.
- `LearningInsights` (from `LearnerProfile.outcomes`): a subject skipped on its last 3 planned days while other work
  got done, a weekday rarely done, a slower week than usual, a subject often rated hard. Shown on Home (`InsightCard`,
  "Got it" hides one for a week) and as a 7 pm local notification at most weekly per alert (`InsightNotifications`);
  Settings → Notifications → "Learning alerts". Messages only promise what Smart planning does once it plans the
  child (after cold start).
- `LearnerPredictor.blend` safety net: the child's own record wins when it has 5+ weighted outcomes in the subject and
  the model disagrees by more than 0.25 (the model had rated a never-done subject at 58 %).
- `HabitAdaptationTests`: skipped English flagged by day 4 and English drops to 15-minute tasks; no alerts for 20
  children who do their work; Friday skipping, slowing down and a hard subject are each caught.

### Open items closed and model retrained (commits `05ae659`, `72580c6`)
- Time learned (Progress totals, charts, day wrap-up) uses the "Time it took" answer (`learnedMinutes`); completion
  percentages stay on planned minutes. Ratings logged with `ratedBy: parent`.
- "Why this plan" uses the planner's blended chance and mentions the usual hour when start times are set.
- Model retrained with revision tasks and subject-avoiding children; 14th input `isRevision`. Held-out simulated
  children, profile → model: AUC 0.700 → 0.756, log loss 0.602 → 0.543, time error 5.24 → 4.71 min.

### Audit and improvements (commits `9b8834b`…`8acc213`, 18 Dec 2026)
- Audit: Core ML predictions are well calibrated on simulated children (error 0.5 %), but the smart plan gave 22 %
  less real study time than the usual plan (days kept shrinking), task descriptions were too childish for teens, and
  the child's name reached the on-device model through the plan note.
- Plan note is now the app's own text (no model). Day size 1.4 × usual finished + top-up of task lengths
  (`LearningBenefitTests`: 94 % study time, 4 % more topics, 65 % vs 57 % finished). Age- and task-aware guide
  instructions (26/26 pass on this Mac; samples in `Docs/TopicGuide-Samples.md`). Weekly summary card (weekend and
  Monday, Sunday 6 pm notification). Take today off (shift every later day by one in order — optionally ending on a free day
  that joins the week, else the last day's planner tasks go to next week; or move the whole day to a chosen day;
  pinned tasks; `shiftingDays`, `movingDay`). Start date asked at setup (nothing planned before it).
- The Mac harness used for the model test lives only in the session scratchpad; recreate it from
  `TopicGuideGenerator` if needed (macOS 27 has FoundationModels).

### Links re-checked, question papers, exam-too-soon advice (18 Dec 2026)
- Every syllabus link re-checked (see `Docs/NIOSSyllabusSources.md`, *Link check*). 93 broken Sociology, History and
  Indian Culture links now use NIOS's own `digital.nios.ac.in`; ICH 223 lesson 8 and Sanskrit 309 lesson 13 have no
  correct NIOS file anywhere and open the subject page. All 1,596 links open. Re-run a check before each release:
  NIOS moves files without notice.
- `SyllabusSubject.papers` (optional `ExamPaper` list) for Grade 10/12: sample paper with marking scheme, the subject's
  own past papers (NIOS has them per subject only for 2011–2015), and NIOS's page of recent sessions (one RAR per
  session for all subjects, not openable on iPhone). Links only, each paper checked. Shown as a folded "Question
  papers" card on the subject page (`SyllabusPapersCard`). Not planned as tasks.
- `ExamReadiness`: topics left vs pace (real new topics a week over the last 28 days once there are 14 days of
  history, else this week's plan) × weeks to the exam less 3 revision weeks. If more than 1.5× what fits (and ≥ 10
  left) a habit alert `examTooSoon` suggests the next session (April–May ↔ October–November) or, for OBE, asking the
  agency. Tests: `ExamReadinessTests`, `QuestionPaperCatalogueTests` (85 Swift tests in all).

## 6. What to build next, in this order

**The owner's list (18 Dec 2026): three things are left; item 3 (widgets) is done.** Items 1 and 2 go together (2 needs 1); item 3 is
independent and local-only, so it can be done first or in parallel. Confirm the scope with the owner before starting
each one; the notes below are a proposal, not decisions, except where marked **Decided**.

### 1. Backend on Supabase (learning data and social features)
- **Progress (19 Dec 2026): sign-in, Community, Chats and Gather run on Supabase** (dev project
  `wvqgfddrnvocchsrwcig`, Mumbai; anon key in `Services/Backend/Backend.swift`). Commits `f69b0a5`…`0274c80`.
  - **Applying SQL:** Claude in Chrome could not connect, so the owner runs every SQL file in the dashboard's SQL
    Editor. Copy with `LC_ALL=en_US.UTF-8 pbcopy < file` — plain `pbcopy` reads the file as Mac Roman and scrambles
    ’ and emoji (this happened once; the sample data file now repairs it). Migrations `…000001`–`…000006` are
    applied, and so are `…000007`–`…000011` (checked 19 Dec 2026). Check a function exists without signing in: POST `/rest/v1/rpc/<name>` with the anon key; "permission
    denied" (42501) means it exists, PGRST202 means it is missing.
  - **Sign-in:** email one-time code (6 digits), templates "Confirm signup" and "Magic Link" in the app's colours,
    sender Learnook <learnook.no.reply@gmail.com> via custom SMTP. Without a key the app falls back to the demo code.
  - **Community** (`CommunityService`, `AppState+CommunitySync`): profile and children uploaded on sign-in and on
    edit; real parents replace `MockData.parents` (`AppState.communityParents`); requests with a note, accept,
    decline, withdraw; requests show as notifications. Sync on app open, Community and Chats (pull to refresh).
  - **Chats** (`ChatService`, `AppState+ChatSync`, `ChatStore.adopt/ensureRemote/mergeRemote`): one thread per
    connected pair (`start_direct_chat`), live via Realtime on `chat_messages`, read ticks from `last_read_at`.
    Photos and voice notes are sent as text placeholders ("📷 Photo") until Storage is added.
  - **Gather** (`GatherService`, `AppState+GatherSync`): when signed in, the list is the server's (no samples).
    Hosting, booking, cancelling, asking and answering (and publishing to FAQs) go to the server; the simulated
    host replies only run signed out. Place counts come from `event_booking_counts`; "Sara and 2 others joined …"
    notifications from `connection_bookings` (connections only). Sample notifications are dropped when signed in.
    Uploaded cover photos stay on the phone (only built-in covers sync).
  - **Sample data (dev only):** `supabase/seed/dev_seed.sql` — 24 parents with children, the 20 gatherings
    (mid-Jan to Feb 2027), bookings, questions, chats between sample parents; every real account gets 4
    connections, 3 past chats and a pending request; real accounts already connected get a past chat. Safe to run
    again. Sample emails end in `@sample.learnook.test`. Never run on production.
  - **Owner's test accounts:** iPhone 18 Pro simulator `50BC0196…` ("KK") and iPhone 18 Pro Max `973499BD…`
    ("Silky Karanwal"), connected to each other. Chats and the "joined" notification were confirmed by the owner.
  - **Live updates (`…000007`, commit `df75b49`):** Realtime also on `events`, `event_questions` and `connections`;
    each booking updates `events.booked_places` (trigger) so connections hear about it without bookings being
    broadcast. `AppState.liveRefresh` waits 0.8 s and runs one `syncGather` (or `syncCommunity` for connections).
  - **Report and block (`…000008`):** `SafetyService`. Chat info has "Report <name>" (reasons, then an offer to
    block) and Block/Unblock goes to `blocks`; server blocks show on every phone's chat (`ChatStore.applyBlocks`) and
    the message policy refuses 1:1 messages between blocked parents. Gather's "Report this event" also files a
    server report when signed in. Reports are read in the dashboard (Table Editor → reports); there is no in-app
    moderation screen. Community profiles have no Report button yet.
  - **Photos and voice (`…000009`):** private bucket `chat-media`, files `<chat id>/<message id>.jpg|m4a`, readable
    and writable only by chat members. Sending uploads the file, then the message (`kind`, `media_path`,
    `media_seconds`); the other phone shows a loading bubble and downloads it after sync (`ChatStore.downloadMedia`,
    40 newest at a time), kept on the phone after that.
  - **Report on profiles and questions:** `Features/Community/ReportDialog.swift` (`.reportDialog`). A parent's
    profile (`ConnectView`) has a ••• menu with Report and Block (`AppState.block`); the host's question list has
    "Report question" on long press. Only for real (signed-in) parents.
  - **Gathering photos (`…000010`):** private bucket `event-media` (`<event>/cover.jpg`, `<event>/photos/<id>.jpg`),
    readable by every signed-in parent; the host uploads the cover, the host and booked families add gallery photos
    (`event_photos` table, live). `GatherService.uploadCover/addPhoto/picture`, cached in Caches/server-media
    (`MediaCache`); `AppState.loadGatherPictures` after each sync.
  - **Push notifications (`…000011`, `supabase/functions/push`):** the app asks for permission after sign-in, saves
    its token (`save_device_token`, sandbox or production) and forgets it on sign-out (`PushService`, `AppDelegate`;
    `aps-environment` in `Homeschool.entitlements`). Triggers on messages, connections, bookings and questions call
    the Edge Function through `pg_net`, using the address and secret in Vault. While the app is open, server
    notifications show as banners except chat messages; a tap opens the chat, gathering (with Q&A) or Community.
    **Needs the one-time setup in `supabase/README.md`** (APNs key, deploy the function, secrets). **The owner
    decided (19 Dec 2026) to do this setup at the next review**, so it is not done or tested yet. Updates
    `…000007`–`…000011` are applied on the dev project (checked). The TypeScript was not type-checked (no Deno on this Mac): check the function's Logs on first use.
  - **Cloud backup page (`…000012`, test purchases only):** Settings → Privacy → Cloud backup (`CloudBackupView`).
    Plans in `StoreKit/Learnook.storekit` (yearly ₹399 / monthly ₹49, first month free), linked to the Homeschool
    scheme, so they load **only when the app is run from Xcode** (installed any other way the button is greyed with a
    note). `CloudBackupStore` (StoreKit 2: buy, restore purchases, renewals, manage subscription) and
    `CloudBackupService` / `AppState+CloudBackup` (back up children, current plan and learning log; restore merges,
    never deletes; automatic backup on app open at most every 12 h). Test purchases are recorded on the server by
    `record_test_cloud_backup`, which only works where `private.app_settings.test_purchases = 'on'` (set by the dev
    sample data, never on production). Real App Store purchases are NOT checked yet: that needs an Edge Function
    calling the App Store Server API, plus the products in App Store Connect. A unit test with `SKTestSession` could
    not load products from `xcodebuild` here (StoreKit went to the real store), so the purchase was not run end to
    end; try it from Xcode (Cmd+R).
  - **Voice and photo fix (`02f6a6d`):** the message query now reads `kind, media_path, media_seconds`, so the receiving
    phone downloads and plays voice messages and shows photos (checked on the simulators).
  - **Sample data still to re-run:** the past sample chats on the owner's phones still show scrambled emoji (e.g.
    "üçé"), so `supabase/seed/dev_seed.sql` (which repairs them and switches test purchases on) has not been run
    since the fix. Run it once more on the dev project before a demo.
  - **Changes PDF** (`Docs/Talks/Decks/ml-model-vs-main-Changes.pdf`): pages 1–10 are the first edition (its commit
    list was dropped at the owner's request); section 9 describes every UI change of this update by screen, with
    screenshots, and no commit lists.
  - **Not done yet:** real App Store purchase checking for cloud backup; production project
    `learnook-prod` and a proper email provider (Gmail SMTP is for testing only); the push setup above.
**Decided by the owner (19 Dec 2026):** use **Supabase on the free plan** for sign-in and the social features
(Community, Chats, Gather). **Children's learning data stays on the phone by default.** Uploading it to the cloud
(backup, sync to another phone) is an **optional paid feature for parents**. The app itself stays free.
- The paid feature is a digital service inside the app, so it must be sold with **Apple In-App Purchase**
  (StoreKit 2, likely an auto-renewing subscription), not an outside payment. The server must check it: a Supabase
  Edge Function verifies the App Store transaction (App Store Server API) and records the entitlement; access rules
  (RLS) let a family write learning-data tables only while entitled. Plan what happens when a subscription ends
  (keep the cloud copy for a grace period, then delete; the phone copy is never touched).
- Free plan limits to watch (check Supabase's pricing page): database size, monthly active users, and **free
  projects pause after a week with no activity**, which matters for a quiet production project. Revenue from the
  paid feature can pay for a Supabase upgrade later. The owner has not set a price yet.

- **Replace the prototypes:** `Services/Auth/AccountStore.swift` (fake email + demo code) with Supabase Auth
  (email one-time code); `MockData` parents, events, posts and chats with real tables. Apple requires **in-app
  account deletion** for any app with accounts. Sign in with Apple is only required if other social logins are added.
- **Tables (first draft):** parent profiles, families, children, weekly plans (per child-week), learning events
  (append-only, stable IDs from `LearningEvent`), task feedback, exam settings; social: public parent profiles,
  connections, events and bookings, posts, chat threads and messages, reports and blocks.
- **Row Level Security on every table.** A parent reads and writes only their own family's rows; social rows follow
  their visibility. The app ships only the anon key; never put the service-role key in the app or in chat.
- **Offline first:** the phone stays the source of truth for planning (it must work with no network). Sync in the
  background with a queue: events are a union by ID; plans are last-writer-wins per child-week but a task done on
  any device stays done (same rules as the old iCloud design in 3b below).
- **Chats:** Supabase Realtime for live messages; push notifications need APNs and an Edge Function. Apple requires
  user-generated content to have **report, block and a way to filter** (guideline 1.2).
- **Privacy and law:** children's data leaving the phone is a big change. Update `PrivacyInfo.xcprivacy`, the App
  Store privacy answers, the Smart planning and Settings → Privacy texts (they say data "stays on this phone"), and
  add a privacy policy. India's DPDP Act 2023 needs verifiable parental consent for children's data and forbids
  tracking or targeted ads at children; suggest the owner checks with a lawyer. Prefer the **Mumbai region**.
- **Swift:** the `supabase-swift` package (Swift Package Manager). Keep sync code behind a protocol so it can be
  tested without a network, like the rest of the app.
- **The owner needs to:** create the Supabase organisation and projects (separate dev and production), pick the
  region, set up email sending (SMTP) for sign-in codes, and give the project URL and anon key.
- **iCloud (3b below)** was the old plan for syncing; Supabase likely replaces it. Ask the owner whether to drop 3b.

### 2. Smart Planning cloud connection
Proposal (confirm with the owner what they mean by this before building):
- **Sync the planner's data** (learning log, feedback, exam date, plans) through item 1, so a new phone or a second
  parent's phone gets the same history and plans — **only for parents who buy the cloud feature**; everyone else
  keeps everything on the phone. **Planning still runs on the phone**, offline.
- **Train on real data:** `MLBackend` reads de-identified events from Supabase (a database view with no names or
  emails, through a read-only role) instead of only simulated children. Same features, training and evaluation;
  ship a new model only if it beats the current one on held-out real children.
- **Deliver new models:** either with app updates (simplest), or download a versioned `.mlmodel` from Supabase
  Storage, check its checksum, compile it on the phone (`MLModel.compileModel`), and fall back to the bundled one.
- **Consent:** a separate parent opt-in for using their data to improve the model, apart from sync. Training data
  can only come from families who uploaded (paid) and agreed. The pilot's A/B
  tools (on hold) could later read from Supabase instead of shared files.
- Apple's Foundation Model stays on the phone and keeps writing only descriptions.

### 3. Widgets — **DONE (19 Dec 2026)**
- Target `LearnookWidgetsExtension` (folder `LearnookWidgets/`, bundle id `KK.Homeschool.LearnookWidgets`), embedded
  in the app. Added by editing `project.pbxproj` the same way as the test target; Xcode reads it fine.
- App Group `group.KK.Homeschool` on both targets (`Homeschool.entitlements`,
  `LearnookWidgets/LearnookWidgets.entitlements`). **Before a device or App Store build, the owner must let Xcode
  register the App Group for team `FVF5ZYCPCM`** (Signing & Capabilities); the simulator needs nothing.
- `Shared/WidgetSnapshot.swift` (in both targets): each child's week, `WidgetTick` queue, `WidgetStore`.
  The app writes it from the `weeklyPlans`/`children`/`selectedChildID` didSets (`AppState+Widgets.swift`,
  `Services/Widgets/WidgetSnapshot+Plans.swift`) and applies queued ticks when it becomes active
  (`setLearningActivity(_:done:at:for:)`, logged as the family's, with the widget's tick time).
- Three widgets (all checked on the simulator Home Screen, 19 Dec):
  - **Today's learning** (child picker, "Show name" switch): small (ring, next task, subject tag), medium (summary
    panel + 3 tasks with tick buttons, unfinished first, Home's subject colours and icons), large (6 tasks, progress
    bar, time left, exam badge), Lock Screen circular/rectangular/inline. Entries at each midnight.
  - **Gatherings**: upcoming events, the family's own first (Going / Hosting / Saved), date blocks; small, medium,
    large, Lock Screen rectangular/inline. The sample events in `MockData` had all passed, so on 19 Dec 2026 they
    moved exactly ten weeks later (`MockData.sampleMoveDays`, 27 Dec 2026 – 14 Feb 2027); saved copies, bookmarks and
    bookings from before follow them (`movedSampleKeys`, `AppState.movingPastSamples`). They will pass again in
    mid-February 2027: replace them with real events from Supabase before then.
  - **Chats** (WhatsApp-style; "Show messages" switch): medium = 4 people with unread badges, small = latest chat,
    large = 6 chats with previews and times, Lock Screen circular unread count. Locked and blocked chats never show.
- Taps open the right place through `learnook://` links handled in `MainTabView.onOpenURL` →
  `AppState.openWidgetLink` (today/child, event by `storageKey`, chat by id). Works without registering a URL scheme.
- The app refreshes widgets from the `events`, `bookmarkedKeys`, `registrations` and chat-thread didSets too.
  Tests: `WidgetTests`, `SampleGatheringTests` (98 Swift tests in all).
- Simulator tip: restore test data with the simulator **shut down** (`xcrun simctl shutdown`), or its settings cache
  can write the old copy back.
- Checked in the simulator (19 Dec): live updates from the app, a tick from the widget applied by the app (logged as
  completed), chat and gathering taps opening the right page. Lock Screen sizes were not checked by eye.

### 3b. Storage choice: "This iPhone only" or "iCloud" — **ON HOLD; probably replaced by Supabase (item 1)**
Problem: a parent who sets up a new phone from scratch loses plans, the learning log and the model's history.
(Backups and Apple's phone-to-phone transfer already carry the data, but that is not enough.)

Build:
- A setting (with its own short explanation) to keep learning data on **this iPhone only** or in **iCloud**, meaning
  CloudKit's **private database** in the parent's own Apple account. No server of ours; the team cannot read it.
- What syncs: children, weekly plans (current and `history|...` weeks), the learning event log, feedback, exam date.
  Written guides can be re-generated, so syncing them is optional.
- Suggested design: `CKSyncEngine` (iOS 17+). Record types per child, per child-week plan, per event. Events are
  append-only with stable IDs, so merging is a union. Plans: last writer wins per week, but never lose a completion
  (a task done on either device stays done). Handle account changes and "iCloud off".
- Turning iCloud on uploads the local data; turning it off keeps the local copy and asks whether to delete the cloud
  copy.
- Needs the iCloud (CloudKit) capability and a container on the owner's Apple developer team (`FVF5ZYCPCM`), plus
  background remote notifications. The owner may need to approve this in their developer account; ask them.
- Update the Smart planning text in Settings → Privacy, which currently says the data "stays on this phone".
- Keep merge logic in plain Swift types so it can be unit-tested without CloudKit.

### Still open (code)
- Past-paper practice as planned tasks: papers are now linked per subject, but NIOS papers aren't split by chapter,
  so planning them needs papers mapped to chapters. Never generate questions with the model.
- Ideas from section 10 of the plan doc, not started: morning check-in, family-level parent time across siblings,
  goals ("finish Science by March"). (Sick day / holiday and the weekly parent summary are done.)

### Phase 6: pilot
- Opt-in, consented export of anonymised event logs (needs a consent screen and a privacy manifest update).
- A/B by child: adaptive vs rule-based, measured with section 9 of the plan doc (completion, plan adherence,
  carry-over, removals, subject coverage, syllabus pace vs exam).
- **Status (18 Dec 2026): tools built, pilot ON HOLD by the owner.** The pilot tools were built and pushed (commit
  `326888c`): Settings → Privacy → "Learning pilot" (consent, A/B arm per child, anonymised file the family shares
  themselves, no server), `Services/Pilot/`, `Models/Pilot/`, `State/AppState+Pilot.swift`, and
  `MLBackend/src/learnook_ml/pilot.py`. The owner then said to leave the pilot for now. Do not ask again about a
  recipient email or recruiting families unless the owner brings it up.
- **Before any App Store release, while the pilot is still on hold:** the "Learning pilot" row is visible to every
  user, and `Homeschool/PrivacyInfo.xcprivacy` declares Product Interaction data (not linked, no tracking,
  analytics). Offer to hide the row and remove that manifest entry (keep the code so it can be switched back on),
  and remind the owner that the App Store Connect privacy answers must match whatever ships.

## 7. Known issues and open items
- Fixed 18 Dec 2026: "Delete account" now also clears each child's learning log, pilot membership, alert history and
  pending learning/exam notifications; the chat "Prototype: show incoming message" button is removed.
- Gather: when signed in, gathering photos the host uploads stay on their phone; other parents see the built-in
  cover.
- Release placeholders still to replace: `AppInfo` in `Features/Profile/SettingsTab.swift` (support email, help,
  terms, privacy and share links all on example.com) and the Terms/Privacy links on the sign-in screen
  (`Features/Auth/LoginView.swift`). The support email subject says "Homeschool support"; the app is Learnook.
- Gather payments are not real: "Pay ₹X & confirm" takes no money and "confirmation sent by email" sends nothing.
  Needs a payment provider (e.g. Razorpay) with item 1; paid online group sessions may need Apple in-app purchase.
- The app is set for iPhone and iPad (`TARGETED_DEVICE_FAMILY = 1,2`): check iPad layouts or make it iPhone-only.
- Fixed 18 Dec 2026: a new chat with no messages no longer shows the date "1/1/01" in the chat list.
- Everything learned is from simulated children; the archetypes are guesses. Real use (or a pilot) is the true test.
- The "why this plan" note and the habit alerts have only been seen in the simulator with hand-made data, not with
  two weeks of real use.
- Task descriptions from the on-device model still need a teacher review on a real Apple Intelligence iPhone.
- The Painting-style generic "Review … notes" task appears only when a subject has no finished topic to revise.
- Before an App Store release: decide on the pilot row and privacy manifest entry (section 6, Phase 6), and make the
  App Store Connect privacy answers match what ships.

## 8. How to work with the owner
- Start by reading the plan doc and running the tests. The owner's current list is section 6, items 1–3 (Supabase,
  Smart Planning cloud connection, widgets). iCloud (3b) and the pilot are on hold; ask before starting either.
  Supabase runs on the free plan; cloud backup of learning data is a paid option for parents (Apple In-App Purchase).
- Explain things simply and briefly: the owner asked plain follow-up questions about iCloud and the pilot.
- State of git (19 Dec 2026): branch `ml-model`, in sync with `origin/ml-model`, 57 commits ahead of `main`
  (which already has `app2.0`). A pull request `ml-model` → `main` was prepared for the owner to open; do not
  merge it unless the owner asks. `gh` is not installed on this Mac.
- Keep a short plan, build in small steps, test in the simulator, and report results plainly, including anything
  not verified.
