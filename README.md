<p align="center">
  <img src="assets/fynn-logo.webp" width="120" alt="Fynn logo" />
</p>

<h1 align="center">Fynn</h1>

<p align="center">
  <b>Placement interview preparation that works offline.</b><br />
  892 questions · 16 sections · 20 companies · answers in simple English and Hinglish
</p>

<p align="center">
  <a href="https://github.com/r1shabhsharma05/Fynn/actions/workflows/ci.yml"><img src="https://github.com/r1shabhsharma05/Fynn/actions/workflows/ci.yml/badge.svg" alt="Build status" /></a>
  <img src="https://img.shields.io/badge/version-1.7.0-22C55E" alt="Version 1.7.0" />
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter&logoColor=white" alt="Flutter 3.50.2" />
  <img src="https://img.shields.io/badge/platform-Android-3DDC84?logo=android&logoColor=white" alt="Android" />
  <img src="https://img.shields.io/badge/questions-892-22C55E" alt="892 questions" />
  <img src="https://img.shields.io/badge/sections-16-E8E8EC" alt="16 sections" />
  <img src="https://img.shields.io/badge/companies-20-E8E8EC" alt="20 companies" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-blue" alt="Apache 2.0 license" /></a>
</p>

<p align="center">
  <a href="https://fynn.r1shabh.me"><b>🌐 Website — fynn.r1shabh.me</b></a>
  ·
  <a href="https://fynn.r1shabh.me/fynn.apk"><b>⬇ Download APK</b></a>
  ·
  <a href="https://youtu.be/2J-Nx1nKj5Y"><b>▶ Watch the launch video</b></a>
</p>

---

## Table of contents

- [About](#about)
- [Screenshots](#screenshots)
- [Features](#features)
- [The question bank](#the-question-bank)
- [Company preparation](#company-preparation)
- [How it works](#how-it-works)
- [Getting started](#getting-started)
- [Project structure](#project-structure)
- [Optional Firebase cloud backup](#optional-firebase-cloud-backup)
- [Privacy and offline behaviour](#privacy-and-offline-behaviour)
- [FAQ](#faq)
- [Contributing](#contributing)
- [Contributors](#contributors)
- [Roadmap](#roadmap)
- [Changelog](#changelog)
- [License](#license)

## About

**Fynn** is a free, offline-first Flutter app for B.Tech students preparing for campus placement interviews. The full question bank ships inside the app, so core preparation works without internet and **no login is needed** to start.

Every answer is written in simple words and follows the same structure: what it means, how it works step by step, a real example, and one line you can say in the interview. Answers are available in **English and Hinglish**, and 516 diagrams explain the questions that need a picture.

> Fynn is Android-only and distributed as an APK from the [website](https://fynn.r1shabh.me) and this repository's releases. It is not on the Play Store yet.

## Screenshots

| Home | Questions | Company | Roadmap |
| --- | --- | --- | --- |
| <img src="docs/screenshots/01-home.jpg" width="200" alt="Fynn Home screen — preparation progress, Question of the Day, quick mock, daily activity" /> | <img src="docs/screenshots/02-questions.jpg" width="200" alt="Fynn Questions screen — 16 sections with real question counts" /> | <img src="docs/screenshots/03-company.jpg" width="200" alt="Fynn Company screen — prepare by company for 20 companies" /> | <img src="docs/screenshots/04-roadmap.jpg" width="200" alt="Fynn Roadmap screen — structured preparation tracks" /> |

| Tools | Profile | Daily streak | My Journey |
| --- | --- | --- | --- |
| <img src="docs/screenshots/05-tools.jpg" width="200" alt="Fynn Tools screen — mock interviews, aptitude, drive plan, resume tools" /> | <img src="docs/screenshots/06-profile.jpg" width="200" alt="Fynn Profile screen" /> | <img src="docs/screenshots/07-streak.jpg" width="200" alt="Fynn daily streak screen — real active days" /> | <img src="docs/screenshots/08-my-journey.jpg" width="200" alt="Fynn My Journey screen — quests and level progress" /> |

All screenshots are real captures of the app — no mockups.

## Features

### Practice

- **892 questions across 16 sections** with search, difficulty filters (Easy / Medium / Hard), bookmarks, mark-done and a revise list.
- **Quick mock** — 5 questions with a timer, model-answer reveal and honest keyword scoring in English or Hinglish.
- **Full timed mock** — 10 questions, 90 seconds each, self-rating and a saved scorecard.
- **Voice mock** — speak your answer and get feedback on speed, filler words and missing key points. Speech recognition may need internet; the app says so before you start.
- **Aptitude quizzes** — 45 questions across Quants, Logical Reasoning and Verbal, with explanations in English and Hinglish.
- **Spaced revision** — rate yourself Again / Good / Easy; questions return after 1, 3, 7 and 14 days.
- **Question of the Day** — a new question every day, on Home and in a daily reminder.

### Company and career tools

- **Prepare by company** — 300 curated questions (15 each) for 20 companies, with a company-wise mock from any company page.
- **Interview experiences** — how hiring usually works at those 20 companies (76 rounds), linked to 238 questions from the bank.
- **Company test patterns** for all 20 companies.
- **Drive plan** — pick a company and drive date; Fynn builds a day-wise plan from company questions, your weak topics and revision.
- **Resume checklist** and **resume viva** — paste your resume and get viva questions from the skills and projects detected on-device. Nothing is uploaded.

### Progress and motivation

- **Streak, XP, levels and badges** based on real active days only — a missed day resets the streak, future dates never count.
- **Daily activity calendar**, monthly and solo quests, and shareable progress and level cards with your real stats.
- **Gentle notifications** — Question of the Day, streak-at-risk nudge and drive countdown, capped at 2 per day with quiet hours and one off switch in Settings.
- **Profile that survives updates** — photo, streak, XP and progress are protected across app updates.
- **Optional cloud backup** — sign in with Google only if you want your progress backed up and restored on a new phone. Skipping it keeps everything on-device.

## The question bank

| Section | Questions |
| --- | ---: |
| HR & Introduction | 20 |
| Projects & Resume | 23 |
| Programming Basics | 17 |
| Programming Languages & OOP | 102 |
| Data Structures & Algorithms | 48 |
| Coding Problems | 60 |
| DBMS & SQL | 153 |
| Operating Systems | 35 |
| Computer Networks | 35 |
| Web Development & APIs | 26 |
| Cybersecurity Basics | 24 |
| System Design | 127 |
| Aptitude & Puzzles | 8 |
| Behavioral & Situational | 53 |
| Questions for the Interviewer | 11 |
| AI & Machine Learning | 150 |
| **Total** | **892** |

Sample answers are frameworks, not scripts — adapt them to your own truthful experience before using them in an interview.

## Company preparation

Company sets cover TCS, Infosys, Wipro, Accenture, Cognizant, HCLTech, Tech Mahindra, Capgemini, Deloitte, IBM, LTIMindtree, Mphasis, Hexaware, Persistent Systems, Zensar, Coforge, Virtusa, Birlasoft, Nagarro and Happiest Minds.

Company rounds and interview experiences describe how the process *usually* works. Round order and counts can change from one hiring drive to the next — always check the official test invite.

## How it works

```mermaid
flowchart TD
    A[Question bank and diagrams<br/>bundled in the app] --> B[Practice screens<br/>questions · company · mock · aptitude]
    B --> C[Local state<br/>progress · streak · XP · bookmarks]
    C --> D[SharedPreferences<br/>on-device storage]
    C -. optional, only if you sign in .-> E[Firebase Auth + Firestore<br/>cloud backup and restore]
    F[Landing site<br/>fynn.r1shabh.me] --> G[APK download and<br/>version check]
```

- The question bank, diagrams, company sets and experiences are compiled into the app — no server is needed for core preparation.
- Progress is stored locally with SharedPreferences and guarded so updates do not wipe streak, XP or profile.
- Firebase is optional: without configuration, or if you skip sign-in, the app runs fully on-device.
- The landing page in `landing/` is served at [fynn.r1shabh.me](https://fynn.r1shabh.me) and hosts the current APK plus `version.json` for in-app update checks.

## Getting started

### Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) 3.50.2 (the version CI uses) with the Android toolchain
- An Android device or emulator

### Run from source

```sh
git clone https://github.com/r1shabhsharma05/Fynn.git
cd Fynn
flutter create --platforms=android .
flutter pub get
flutter run
```

> The Android platform folder is generated locally with `flutter create`, so it is not committed to this repository.

On Windows for the first time? See
[Windows first setup and troubleshooting](CONTRIBUTING.md#windows-first-setup-and-troubleshooting)
in the contributing guide.

### Run without Firebase secrets

No Firebase project, API key or `google-services.json` is needed for normal
development. Clone the repository and use the commands above without any
`--dart-define` values. Core preparation, local progress, bookmarks, mocks and
tests work on-device. Google sign-in, cloud backup and Firebase Analytics stay
unavailable until a maintainer supplies Firebase configuration at build time.
Never commit Firebase files or secrets; see [CONTRIBUTING.md](CONTRIBUTING.md).

### Test and analyse

```sh
flutter test
flutter analyze
```

CI runs on every pull request and push to `main` — analysis, tests and a debug APK build. It never publishes anything: the release APK is built and published only when the maintainer manually starts the release workflow.

## Project structure

```text
Fynn/
├── assets/            # Logo, profile and level artwork
├── docs/
│   ├── screenshots/   # Real app screenshots used in this README
│   └── FIREBASE_SETUP.md
├── landing/           # Website served at fynn.r1shabh.me (APK + version.json)
├── lib/
│   ├── main.dart      # App entry: local progress, reminders, launch
│   ├── app.dart       # Splash, home and bottom navigation
│   ├── data/          # Question bank, diagrams, companies, experiences
│   ├── features/      # Feature modules
│   ├── screens/       # Questions, company, mock, aptitude, share
│   ├── share/         # Shareable progress and level cards
│   ├── state/         # Progress, activity and mock results
│   └── widgets/       # Shared UI components
├── test/              # Unit and widget tests
├── firestore.rules    # Firestore security rules for optional backup
└── pubspec.yaml
```

## Optional Firebase cloud backup

Cloud backup is opt-in. To run it against your own Firebase project, follow [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md). Configuration is supplied at build time — never commit `google-services.json`, keystores or API keys to this repository. The Firestore rules in `firestore.rules` restrict each user to their own backup document.

Without Firebase configuration the app still builds and runs; sign-in and backup simply stay unavailable.

## Privacy and offline behaviour

- **No login needed** for core preparation. Google sign-in exists only for optional cloud backup.
- Core practice works offline. Voice recognition, question-pack/update checks and cloud backup need internet, and the app labels them as online features.
- Progress, bookmarks and resume-viva analysis stay on your device unless you enable cloud backup.
- Anonymous Firebase Analytics counts app opens and screens so the app can improve. It does not collect your name or email.
- Privacy policy: [fynn.r1shabh.me](https://fynn.r1shabh.me) (also linked from Settings → About in the app).

## FAQ

**Does Fynn work offline?**
Core prep works offline: the question bank, company sets, mocks and aptitude quizzes are inside the app. Voice mock usually needs internet. Cloud backup and update checks always do.

**Do I need to log in?**
No login needed. Google sign-in is only for optional cloud backup.

**How do I install the APK?**
On your Android phone, [download the APK](https://fynn.r1shabh.me/fynn.apk) and open the file. Android may ask you to allow installs from your browser. Allow it, then tap Install.

**Will my streak survive an update?**
Yes, if you install the new APK over the old one. Your streak, XP and progress stay on the phone. If Android refuses the update, don't uninstall yet: see the next question. Versions before 1.4.0 can't update in place, because the package name changed.

**What happens if I uninstall the app or change phones?**
Without a backup, your progress is lost. To keep it, export a backup under Settings → Backup & restore first, then import it on the new install.

**Can I use Fynn on an iPhone or from the Play Store?**
Not now. Fynn is Android-only and comes as an APK from the website and this repository's releases.

**How can I contribute or report a wrong answer?**
Start with the [contributing guide](CONTRIBUTING.md). For a wrong answer, use the [question correction template](https://github.com/r1shabhsharma05/Fynn/issues/new?template=question_correction.yml).

## Contributing

Contributions are welcome — question quality, accessibility, tests and documentation are all useful. Read the **[contributing guide](CONTRIBUTING.md)** first: setup, ground rules, question-bank format and the pull request workflow all live there. New here? Pick a [good first issue](https://github.com/r1shabhsharma05/Fynn/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22).

1. Pick an unassigned [good first issue](https://github.com/r1shabhsharma05/Fynn/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22+no%3Aassignee) and comment with your plan before starting, so work is not duplicated.
2. Wait for the maintainer to confirm or assign it. The maintainer aims to reply within two working days; if there is no reply, add one polite follow-up instead of opening a duplicate pull request.
3. Fork the repository and create a branch from `main`.
4. Keep the change limited to that one issue. For answers, use simple English with an example and an interview line; add the Hinglish version where the section has one.
5. Run `flutter analyze` and `flutter test`, then open a pull request that links the issue with `Fixes #123`.
6. Never commit secrets, keystores, `google-services.json` or `.env` files.

Found a wrong answer or a broken screen? [Open an issue](https://github.com/r1shabhsharma05/Fynn/issues/new) with the question or screen name and what you expected.

## Contributors

Fynn is built and maintained by [Rishabh Sharma](https://github.com/r1shabhsharma05).
Every merged pull request earns a place here and in the
[contributors graph](https://github.com/r1shabhsharma05/Fynn/graphs/contributors) —
question writers, testers, docs and code contributors all count.
Pick a [good first issue](https://github.com/r1shabhsharma05/Fynn/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22)
and your name could be next.

## Roadmap

- Roadmap tab content — structured tracks are in the app; card content is coming soon.
- More aptitude questions and company-pattern verification.
- Accessibility labels and empty-state polish (tracked in issues).

## Changelog

| Version | Date | Highlights |
| --- | --- | --- |
| **1.7.0** | 22 Dec 2026 | Company, Streak, My Journey, Roadmap, Bookmark, Voice Mock, Drive Plan and Settings screens; level share cards; optional Google cloud backup with unique username; English-only UI with Hinglish inside answers; performance pass |
| **1.6.0** | 21 Dec 2026 | New Home, Questions, question detail, Tools and Profile screens; editable profile; update data-loss guard for streak/XP/progress |
| **1.5.0** | 21 Dec 2026 | Streak, quests and share screens; liquid-glass controls; Settings About with Share and Privacy Policy |
| **1.4.0** | 19 Dec 2026 | Package renamed to `com.rishabhsharma.fynn` (older installs do not auto-update — install fresh); public privacy policy |

## License

Licensed under the [Apache License 2.0](LICENSE). You may use, modify and distribute this project, including commercially, as long as you keep the copyright and license notices. The license does not grant permission to use the Fynn name or logo.

Copyright 2026 Rishabh Sharma

---

<p align="center">
  Built by <a href="https://github.com/r1shabhsharma05"><b>Rishabh Sharma</b></a> ·
  <a href="https://fynn.r1shabh.me">fynn.r1shabh.me</a> ·
  <a href="https://r1shabh.me">r1shabh.me</a>
</p>
