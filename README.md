# Learnook (Homeschool)

SwiftUI app for NIOS homeschooling families. Open `Homeschool.xcodeproj`, pick the **Homeschool** scheme and run.
Requires Xcode with the iOS 18.0 SDK or later; the deployment target is **iOS 18.0**, set once at project level.

The targets use Xcode's folder-synchronised groups, so files added to or moved within `Homeschool/`, `Shared/`,
`LearnookWidgets/` and `HomeschoolTests/` are picked up automatically. There is nothing to register in the project file.

## Project layout

```
Homeschool/
├── App/            App entry point, root flow switcher, tab bar, global pop-up, help and legal addresses
├── State/          AppState (single observable store), split into focused extensions
├── Models/         Plain value types, no UI
│   ├── Family/       Child, Account, PhoneNumber
│   ├── NIOS/         Age rules, curriculum rules + catalogue, syllabus, task ideas, activity guides, exams
│   ├── Learning/     Weekly plan, progress, learning log, learner profile
│   ├── Gather/       Event, questions, registration, booking QR code, Place
│   ├── Community/    Parents, notifications
│   ├── Chat/         Threads, messages, labels
│   └── Pilot/        Enrollment in the learning pilot
├── Services/       Everything behind the screens
│   ├── Planning/     PlanEngine (rule-based and adaptive), PlanValidator, learning log, revision, exam readiness
│   ├── Language/     Task guides written by Apple's on-device model, and the note on why a plan looks as it does
│   ├── Backend/      Supabase: sign-in, community, gatherings, chats, reports, cloud backup, push
│   ├── Chat/         Chat store and voice messages
│   ├── Reminders/    Local notifications, one file per kind
│   ├── Persistence/  Preferences, Keychain, files
│   └── Auth · Location · Pilot · Sample (demo data) · Widgets
├── DesignSystem/   Typography, view styles, reusable components, mascot
├── Features/       One folder per screen group: views, and small types for what they show
│   └── Auth · Onboarding · ChildSetup · Home · Planner · TaskDetail · Progress · Syllabus
│       Gather · Community · Chats · Profile
├── Resources/      NIOSSyllabus.json, LearnerOutcomes.mlmodel (trained in MLBackend)
├── PrivacyInfo.xcprivacy   Privacy manifest
└── Assets.xcassets
Shared/             Used by the app and its widgets: colours, widget data and links
LearnookWidgets/    Home Screen and Lock Screen widgets, one folder per widget
HomeschoolTests/    Unit tests; run with the Homeschool scheme's Test action
MLBackend/          Offline Python training for the adaptive planner (see MLBackend/README.md)
supabase/           The server: database, push function and sample data (see supabase/README.md)
StoreKit/           Test prices for the cloud backup, so a purchase can be tried from Xcode
Docs/               Design notes and syllabus sources
```

Large screens are made of small views, one per file. Large types are split into `Type.swift` plus `Type+Area.swift`
extensions (for example `ChatStore+Lists.swift`). Members that the extensions share are internal, not `private`.

## Conventions

- One primary type per file, named after the file. Small private helpers live next to the view that uses them;
  shared helpers go to `DesignSystem` or the feature's `*Components.swift`.
- `AppState` keeps all stored properties in `State/AppState.swift` (`@Observable` cannot synthesise
  observation for stored properties declared in extensions). Behaviour lives in `AppState+<Area>.swift`.
- `///` documents what a declaration is for. `//` is only used inside code for a *why* that the code
  cannot show. `// MARK: -` separates sections, `// TODO:` marks prototype-only code.
- Views never talk to `UserDefaults`, Keychain or notifications directly; they go through `AppState` or a service.

## Appearance, accessibility and localisation

- **Light appearance only, on purpose.** The pastel palette and illustrations were designed on a warm off-white page and
  many screens use inline colours beside `Theme`. The lock lives in `HomeschoolApp` (`preferredColorScheme`) and the
  `UIUserInterfaceStyle = Light` build setting. Dark Mode needs a dark variant for every `Theme` token and inline colour
  (best as colour sets in `Assets.xcassets`), then removing both locks.
- **Dynamic Type.** Text uses `scaledFont`, which follows the text-size setting. Its `maxScale` cap protects tight layouts
  at standard sizes and is lifted to at least 2x once an accessibility size is chosen. A few sizes are deliberately
  proportional to their container (avatar initials, event artwork) and do not scale.
- **VoiceOver.** Icon-only buttons carry an `accessibilityLabel`; decorative chevrons are hidden.
- **Localisation.** The app is English only for now. When that changes, add a String Catalog (`Localizable.xcstrings`)
  and the language in the project's Localizations list; Xcode fills the catalog on the next build.
- **Privacy.** `PrivacyInfo.xcprivacy` declares `UserDefaults` access (reason `CA92.1`) and the learning pilot's anonymous
  log. What the server stores (profiles, messages, photos) must be added before release.

## Prototype code

Code that is only for the prototype carries a `// TODO:` note: the sample data (`MockData`, `SampleChats` and the demo
questions in `AppState+HostQuestions`), `AccountStore`, and Apple and Google sign-in (`SocialAuth`). They are meant to be
replaced by the real server.
