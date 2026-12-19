# Prompt: Learnook website

Copy everything below the line into a website builder or an AI coding tool.

---

Build a marketing website for **Learnook**, an iPhone app for families who homeschool their children for India's
NIOS board (National Institute of Open Schooling). The site must look and feel exactly like the app: same colours,
same rounded cards, same soft lilac accents, same calm and friendly tone. It is a single responsive site (mobile
first, also great on desktop), light appearance only (no dark mode), fast, and accessible (WCAG 2.1 AA).

## 1. Who it is for and the message

- **Audience:** parents in India who homeschool (or are thinking about it), mostly on phones, often busy and
  unsure where to start. Secondary: grandparents and tutors who help.
- **One-line promise (hero):** "Homeschooling, planned for your child." Supporting line: "Learnook plans each week
  around how your child really learns, follows the NIOS syllabus, and connects you with families nearby."
- **Tone:** warm, plain, reassuring, short sentences, no jargon, no hype words ("revolutionary", "AI-powered" in
  headlines). Talk to the parent ("you", "your child"). Never shame or pressure. British/Indian English spelling
  (colour, programme is fine but prefer plain words).
- **Main call to action:** "Download on the App Store" (Apple's official badge). Secondary: "See how it works"
  (scrolls down). The app is free; Cloud backup is optional and paid.

## 2. Visual design (match the app exactly)

### Colours (use these hex values as CSS variables)

| Role | Hex | Where |
|---|---|---|
| Page background (warm off-white) | `#FAFAF8` | whole page |
| Card / surface | `#FFFFFF` | cards, nav bar |
| Alternate warm section | `#F8F6F0` (linen) | every other section band |
| Ink (main text, primary button) | `#1B1D1C` | headings, body, primary button fill |
| Secondary text | `#6E6E78` | captions, small print |
| Purple-grey body text | `#77748F` | card descriptions, subtitles |
| Deep purple accent | `#3D2FA0` | icons, links, small highlights |
| Accent purple | `#7457C8` | selected states, checkmarks, focus ring |
| Lilac fill | `#EFEBFC` | icon tiles, highlight boxes, selected cards |
| Lilac border | `#DDD7F5` | card borders |
| Lavender | `#D0C8FA` | big decorative shapes, gradients |
| Chip fill | `#F0EFF8` | tags/chips |
| Card border (neutral) | `#EFECE6` | neutral cards, dividers |
| Field fill | `#F0F0F3` | inputs, search bars |
| Pink | `#F7C9C9` / light `#FFF0F0` | Community cards, a warm accent section |
| Yellow | `#FFF7B0` | small "new" highlights, sticky-note feel |
| Lime | `#E6F56E` | sparing pop (one badge, one underline) |
| Coral | `#F0937E` | sparing (illustration accents only) |
| Muted tab purple | `#6F6A9A` | selected nav item |

Rules: lots of off-white space; colour comes from soft pastel cards, never from big saturated blocks. Text is
always ink or the purple-greys, never pure black on pure white for long text. Gradients only lilac → lavender at
low opacity (like the app's "Organizer" banner: `linear-gradient(90deg, #EFEBFC, rgba(208,200,250,.5))`).

### Typography

- Font: Apple's system font: `-apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", Inter,
  "Helvetica Neue", Arial, sans-serif`. (Inter is the closest free fallback.)
- Headings: heavy/bold, tight letter-spacing (−0.5px on large sizes), ink colour. Hero 52–64px desktop / 36–40px
  mobile, weight 800. Section titles 34–40px / 28px, weight 700–800. Card titles 19–20px, weight 700.
- Body 17px (app's body size), line-height 1.5, weight 400; card descriptions 15–16px in `#77748F`;
  captions/small print 13px in `#6E6E78`.
- Respect user font scaling (use `rem`), never below 13px.

### Shapes, spacing, depth

- Corner radius: **24px** for cards and images (the app's card radius), **14px** for small tiles, **full pill**
  (capsule) for buttons, chips and the nav bar. Icon tiles are 34–44px squares with 11–14px radius, lilac fill,
  deep-purple icon (exactly like the app's ProfileCard header icons).
- Spacing scale 8 / 16 / 24 px (app's s/m/l), sections 96px apart on desktop, 64px on mobile. Content width
  1120px max; text blocks 640px max.
- Cards: white, 1px border `#DDD7F5` (lilac) or `#EFECE6` (neutral), radius 24, padding 20–24px, almost no
  shadow (at most `0 1px 2px rgba(27,29,28,.04)`). Floating elements (nav bar, phone mockups) get a soft shadow
  `0 16px 40px rgba(27,29,28,.12)` like the app's floating bottom bar.
- "Glass" only for the sticky nav: white at 80% with `backdrop-filter: blur(20px)`, pill-shaped, thin border
  `rgba(27,29,28,.12)`, like the app's floating tab bar.

### Buttons and controls

- **Primary:** ink `#1B1D1C` capsule, white text, 17px semibold, min-height 56px, full width on mobile. Hover:
  `#2E2F30`; pressed: scale .98. Disabled: `#AFAFB4`.
- **Secondary / text button:** deep purple `#3D2FA0` text, no fill, semibold (like "Restore purchases", "View
  profile").
- **Chips:** `#F0EFF8` fill, 14px, capsule, 6×12px padding (like interest tags "Space · Creative play").
- **Selected option card:** lilac fill at 60%, 2px `#7457C8` border, filled purple check circle (like the Cloud
  backup plan picker). Unselected: off-white fill, 1px `#EFECE6`, grey circle.
- Focus ring: 3px `#7457C8` at 40% opacity, offset 2px. Every control at least 44×44px.

### Icons and imagery

- Icons: SF Symbols style, outline, 1.75px stroke, rounded caps (use Lucide or Phosphor "regular"), deep purple
  `#3D2FA0` inside lilac tiles.
- Use **real app screenshots** inside clean iPhone frames (from the repo `Screenshots/ui-changes/` and
  `Docs/Talks/Decks/ml-model-vs-main-Changes.pdf`): Home week card, Today's to-dos, weekly summary, Gather list,
  Community parent card, Chats with a voice message, Cloud backup page, Home Screen widgets.
- Illustrations: the app's own pastel art (mascot "HomeMascot", "LoginIllustration", "LearningCelebration",
  Explore art) from `Homeschool/Assets.xcassets`. Soft, rounded, friendly; never stock photos of children.
- Never show a real child's face or full name. Sample names only (Maya, Arya, Leo).

## 3. Page structure (single page + 4 small pages)

### Sticky nav (pill, glass)
Logo "Learnook" (wordmark, bold ink, small lilac leaf/book mark) · How it works · Gather · Community · Privacy ·
Pricing · **Download** (small ink capsule). On mobile: logo + Download + a menu button opening a full-width sheet
with rounded top corners (like the app's sheets).

### 1. Hero
- Left: headline, supporting line, App Store badge + "See how it works" text button, a trust line in small text:
  "Free to use · Made for NIOS · Your child's learning stays on your phone".
- Right: two overlapping iPhone mockups (Home with "Your week" card and the mascot; Today's to-dos), on a big
  soft lavender blob shape. Small floating chips around them, styled like app chips: "Why this plan: Friday is
  lighter", "Maya finished 15 of 20 tasks", "NIOS · Level B".
- Background: off-white with one faint lilac radial glow behind the phones.

### 2. "A week that fits your child" (Smart planning)
Three white cards in a row (stack on mobile), each with a lilac icon tile:
1. **Plans around real learning**: "Learnook watches which subjects get done and how long tasks really take, and
   plans the coming days to fit." (icon: wand/sparkles)
2. **Follows the NIOS syllabus**: "Every chapter and topic for Level A, B and C, Secondary and Senior Secondary,
   linked to the official NIOS material, with past question papers." (icon: book)
3. **Ready for the exam**: "Set the exam date; revision gets added near the end, and you're told early if the
   syllabus won't fit in time." (icon: calendar with check)
Below: a wide card showing the "Why this plan" note and the "How did it go?" quick-answer chips (Quicker / About
right / Took longer · Easy / Okay / Hard), styled exactly like the app.

### 3. "Made for real family days"
Split section, linen background. Screenshot of "Take today off" + "Day off: the week shifts". Bullet list with
check icons: one-tap day off for a sick day or holiday; the whole week shifts so nothing is lost; a weekly summary
for parents ("Went well / Needs attention"); gentle habit alerts ("Maya keeps skipping English") with a
suggestion.

### 4. Gather: "Learn together, nearby"
Grid of 3 event cards copied from the app's Gather cards: pastel cover (lilac, pink, mint) with a big rounded
icon, title ("Mini Science Fair", "Clay & create", "Nature explorers"), date line "SUN, 27 DEC • 10:00 AM IST",
"In person · Potheri", host line, "3 going" with a people icon, heart and share buttons in a small dark-glass pill
on the cover. Text: book a place, ask the host a question, see which families you know are going, share photos
after. Small note: "Families you know are going" notification mock in a white card.

### 5. Community and Chats: "Find your people"
Pink-tinted section (`#FFF0F0` band). Left: a parent card exactly like the app (pink header with a white circle
initial "M", name "Meera Iyer", area "Potheri", short bio, interest chips, "View profile" text button and a black
"Connect" capsule). Right: a chat mockup with grey incoming and pink outgoing bubbles, read ticks, a voice
message bubble with a play button and "0:09", and a photo bubble. Points: connect with a note, chat one-to-one or
in groups, photos and voice messages, report and block anything.

### 6. Widgets
Home Screen mockup with the Today widget (subject colours, tick buttons), Gatherings and Chats widgets. One line:
"Tick tasks and see what's next without opening the app."

### 7. Privacy: "Your child's learning stays with you"
Big lilac card with a shield icon. Plain-language points, each with an icon tile:
- Learning data stays on your phone. Nothing about your child's learning goes to the cloud unless you turn on
  Cloud backup.
- Your child's name never goes to any model, and nothing is used for ads. No tracking.
- Other parents only see your area, never where you are. You choose whether your profile is shown.
- Report and block are always one tap away; the Learnook team reviews every report.
- Delete your account any time from Settings; your server data goes with it.
Link: "Read our privacy policy".

### 8. Pricing
Two cards side by side, styled like the app's plan picker:
- **Learnook: Free.** Planning, syllabus, Gather, Community, Chats, widgets. Button: "Download".
- **Cloud backup: ₹49 a month or ₹399 a year** (badge "Save 30%" in lilac), first month free. "Keep a safe copy
  of your children's learning and restore it on a new phone." Small print: "Paid through your Apple ID. Cancel any
  time in Settings → Apple ID → Subscriptions." (Mark prices as placeholders until final.)

### 9. FAQ
Accordion of white cards (24px radius, chevron), 6–8 questions: Is Learnook only for NIOS? Which levels? Does it
work offline? Is my child's data safe? Do I need Cloud backup? How do gatherings work, and are they safe? Can two
parents use it? How do I delete my account?

### 10. Final call to action
Centered, lavender-to-lilac soft gradient card: mascot illustration, "Start your first week tonight." App Store
badge.

### Footer
Linen background. Wordmark, one-line description, links: Privacy policy, Terms, Support (email), Child safety,
Delete my account (explains how), Press. "Made in India." Small copyright line.

### Extra pages (same style, simple text layout, 640px column)
- **/privacy**: privacy policy (children's data, DPDP Act 2023 parental consent, what goes to the server and why,
  Supabase in Mumbai, retention, deletion, contact).
- **/terms**: terms of use, community rules (respectful, no selling, child safety), reporting.
- **/support**: FAQ plus a contact form (name, email, message; no phone number required).
- **/delete-account**: steps in the app, and a request form for people who no longer have the app (Apple and
  Google require this).

## 4. Motion and interaction

- Gentle only: fade-up 12px on scroll (200–300 ms, ease-out), phone mockups float 4px slowly. No parallax
  jumps, no autoplay video with sound. Respect `prefers-reduced-motion` (turn all motion off).
- Hover on cards: border turns `#7457C8` at 40%, lift 2px.
- The plan-picker cards in Pricing are clickable (purely visual) to echo the app.

## 5. Technical requirements

- Build with **Next.js (App Router) + Tailwind CSS** (or Astro + Tailwind). Put every colour, radius and spacing
  value above into the Tailwind theme as named tokens (`ink`, `lilac`, `lilacBorder`, `gatherAccent`, `linen`…).
- Static export, Lighthouse 95+ on all four scores, images as AVIF/WebP with width/height set, fonts
  self-hosted or system only (no blocking web fonts).
- SEO: title "Learnook: homeschool planning for NIOS families", description, Open Graph image (hero phones on
  lilac), `SoftwareApplication` structured data, sitemap, robots.txt. Smart App Banner meta tag for the App Store.
- Accessibility: semantic headings in order, alt text for every screenshot describing what it shows, visible
  focus, 4.5:1 contrast for text (check `#77748F` on white at ≥15px), keyboard-navigable accordion and menu.
- No cookies or analytics by default; if analytics are added, use a cookieless, privacy-friendly one and say so
  in the privacy policy. No third-party trackers anywhere (it's a children's education product).
- Content in one file (`content/site.ts`) so text can be edited without touching layout.

## 6. Don'ts

- No dark mode, no neon, no heavy shadows, no sharp corners, no stock photos of children, no countdown timers or
  pushy pop-ups, no fake reviews or invented user numbers. Don't promise exam results. Don't say "AI" in
  headlines; explain what the planning does in plain words.
