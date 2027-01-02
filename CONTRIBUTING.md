# Contributing to Fynn

Thanks for your interest in Fynn — a free, offline-first placement interview
prep app for B.Tech students, live at [fynn.r1shabh.me](https://fynn.r1shabh.me).

This guide is the single source of truth for contributing. If you follow it,
your pull request can be reviewed and merged without back-and-forth.

## Code of conduct

Be respectful and constructive. Harassment, spam and personal attacks are not
tolerated. See [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Ways to contribute

- **Code** — bug fixes, accessibility, tests, performance, small features.
- **Question bank** — new questions, simpler answers, Hinglish versions,
  diagrams, company-pattern corrections with a public source.
- **Docs** — README, setup guides, screenshots.
- **Testing** — install the APK, try real flows on a real phone, report bugs
  with steps and screenshots.

New here? Start with an unassigned
[good first issue](https://github.com/r1shabhsharma05/Fynn/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22+no%3Aassignee).
Good first issues should state the problem, expected result, files to inspect,
acceptance criteria and verification steps. Comment with your plan before you
start so two people do not build the same thing, then wait for the maintainer
to confirm or assign it. The maintainer aims to reply within two working
days. If there is no reply, add one polite follow-up; do not open a duplicate
pull request for an issue someone else is already working on.

## Ground rules

1. **One issue, one pull request.** Keep changes small and focused. A PR that
   fixes one thing well merges faster than a PR that changes ten things.
2. **Discuss big changes first.** New screens, new dependencies, data-model
   changes and design overhauls need an issue and maintainer agreement before
   you write code.
3. **Offline-first is non-negotiable.** Core preparation must work without
   internet and without login. Any feature that needs the network must be
   optional and clearly labelled in the UI.
4. **Honest copy only.** No fake numbers, ratings, testimonials or user
   counts. Never claim "fully offline" or "no login" — the correct wording is
   "core prep works offline" and "no login needed" (Google sign-in exists only
   for optional cloud backup).
5. **Never commit secrets.** No API keys, keystores, `google-services.json`,
   `.env` files or tokens — in code, commits, issues or screenshots. Firebase
   configuration is supplied at build time through `--dart-define` values and
   CI secrets. If you accidentally commit a secret, tell the maintainer
   immediately so it can be rotated.
6. **Do not break user data.** Streak, XP, profile and progress must survive
   app updates. Changes to stored data need a migration path and a test.
7. **Respect the question bank format** (see below). The bank is append-only:
   existing question order defines question IDs, so never reorder or delete
   existing questions.
8. **AI-assisted contributions are welcome, but you own the result.** Read,
   run and understand every line you submit. Do not open pull requests you
   cannot explain. Mass-generated, untested PRs will be closed.

## Development setup

### Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) **3.50.2** (the
  version CI uses) with the Android toolchain
- An Android device or emulator
- Git

### Clone and run

```sh
git clone https://github.com/r1shabhsharma05/Fynn.git
cd Fynn
flutter create --platforms=android .
flutter pub get
flutter run
```

The `android/` folder is generated locally and is not committed. CI applies
the same Android patches (compile SDK, package name `com.rishabhsharma.fynn`,
app label, voice/notification manifest entries) through
`tool/ci/prepare_android.py`. If your local build needs those patches, run:

```sh
python3 tool/ci/prepare_android.py
```

### Firebase is optional

You do **not** need Firebase, an API key or `google-services.json` to develop
Fynn. Clone the repository and run the commands above with no `--dart-define`
values. Core preparation, local progress, bookmarks, mocks and tests work
on-device; Google sign-in, cloud backup and Firebase Analytics stay
unavailable. To test backup against your own Firebase project, follow
[docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md) and pass values with
`--dart-define`. Never commit your Firebase files.

### Windows first setup and troubleshooting

First time on Windows? This is the short path from a fresh machine to
Fynn running on an emulator or phone. The commands follow the official
Flutter Android setup guide
(<https://docs.flutter.dev/platform-integration/android/setup>).

1. **Install the prerequisites.** [Flutter](https://docs.flutter.dev/get-started/install)
   **3.50.2** (the version CI uses), the latest stable
   [Android Studio](https://developer.android.com/studio), and Git.
   Open a **new** terminal after installing so `flutter` is on your
   `PATH`.
2. **Install the Android SDK tools.** In Android Studio open
   **Tools → SDK Manager → SDK Tools** and make sure **Android SDK
   Build-Tools**, **Android SDK Command-line Tools**, **Android
   Emulator**, and **Android SDK Platform-Tools** are installed
   (tick anything missing, then **Apply**).
3. **Accept the Android licences** and read each one before agreeing:

   ```sh
   flutter doctor --android-licenses
   ```

4. **Check the setup:**

   ```sh
   flutter doctor
   ```

   Fix anything reported under **Android toolchain** or **Android
   Studio**, then run `flutter doctor` again until those sections are
   clean.
5. **Start a device.** Either create and start an emulator in Android
   Studio (**Tools → Device Manager → Create Virtual Device**, pick a
   phone and a system image, then press the run icon), or connect a
   physical phone with **Developer options** and **USB debugging**
   enabled — on Windows, install your phone maker's OEM USB driver
   first, and accept the "allow USB debugging" prompt on the phone.
   Confirm Flutter can see it:

   ```sh
   flutter emulators
   flutter devices
   ```

   At least one entry should show the **android** platform.
6. **Clone and run Fynn:**

   ```sh
   git clone https://github.com/r1shabhsharma05/Fynn.git
   cd Fynn
   flutter create --platforms=android .
   flutter pub get
   flutter run
   ```

   The `android/` folder is generated locally by `flutter create` and
   is not committed. If your local build needs the same Android patches
   CI applies, run `python3 tool/ci/prepare_android.py` (see "Clone and
   run" above).

You do **not** need Firebase, an API key, or `google-services.json` for
any of this — see "Firebase is optional" above. Never commit Firebase
files or secrets.

Common first-run problems:

| Problem | Next step |
| --- | --- |
| `flutter` is not recognized as a command | Flutter's `bin` folder is not on your `PATH`, or the terminal was opened before installing. Add it to `PATH`, open a new terminal, and retry `flutter doctor`. |
| "Some Android licenses not accepted" | Run `flutter doctor --android-licenses` and accept each licence, then re-run `flutter doctor`. |
| `flutter doctor` says the Android SDK Command-line Tools are missing | Android Studio → **Tools → SDK Manager → SDK Tools** → tick **Android SDK Command-line Tools**, **Apply**, then re-run `flutter doctor`. |
| `flutter run` finds no device | Start the emulator first (Device Manager run icon) or reconnect the phone with USB debugging on, then check `flutter devices` shows an android target. |
| `android/` folder missing or the build complains about it | It is generated, not committed: run `flutter create --platforms=android .` in the repo root, then `flutter pub get`. |
| Build asks for `google-services.json` or a Firebase key | You do not need one for normal development. Run with no `--dart-define` values; do not add Firebase files to the repo. |

### Tests and analysis

Run both before every pull request — CI runs the same checks:

```sh
flutter analyze
flutter test
```

Golden screenshot tests (`test/golden_*_test.dart`) compare exact pixels, so
their result depends on the machine that renders them. CI runs them in a
separate non-blocking job and uploads diff images on failure; the required
CI check runs every other test. Run the golden tests locally before any UI
change and update goldens only when the design change is intentional:
`flutter test --update-goldens test/golden_*_test.dart`.

New logic needs a test. Bug fixes need a test that fails before the fix and
passes after it, where that is practical.

## Project layout

```text
lib/
├── main.dart      # Entry point: local progress, reminders, launch
├── app.dart       # Splash, home, bottom navigation
├── data/          # Question bank, diagrams, companies, experiences
├── features/      # Feature modules
├── screens/       # Questions, company, mock, aptitude, share
├── share/         # Shareable progress and level cards
├── state/         # Progress, activity, mock results (SharedPreferences)
└── widgets/       # Shared UI components
```

## Contributing questions and answers

The question bank lives in `lib/data/question_bank.dart`. Every answer must:

- Use **simple English** — short sentences, easy words, no jargon without an
  explanation.
- Follow the structure: what it means → how it works step by step →
  `Example:` → `Interview line:` (one line the student can say).
- Include the **Hinglish version** where the section already has one. UI text
  stays English; Hinglish lives only inside answers.
- Be factually correct. Every new or changed question, company pattern
  and hiring round needs a public source link in the pull request
  description so reviewers can verify the facts.
- Not duplicate an existing question — search the bank first.

If you add questions, update the section counts in `README.md` in the same
pull request, and append new questions without reordering existing ones.

## Code style

- Follow `flutter_lints` (see `analysis_options.yaml`); `flutter analyze`
  must pass with no errors.
- Match the surrounding code: naming, file layout and widget patterns.
- Comment **why**, not what. Delete dead code instead of commenting it out.
- Prefer the standard library and existing dependencies. A new dependency
  needs justification in the issue first.
- Keep scrolling screens fast: no backdrop blur on scrolling cards, lazy
  lists for long content, images decoded at display size.

## Your first pull request

1. Choose one unassigned good first issue and read its acceptance criteria.
2. Comment with the files you plan to change and how you will verify the fix.
3. Wait for maintainer confirmation or assignment before writing code.
4. Make the smallest complete change for that issue only.
5. Run the verification steps in the issue plus `flutter analyze` and
   `flutter test`.
6. Open the pull request with `Fixes #123`, a short explanation, test results
   and screenshots for UI changes.
7. Respond to review comments in the same branch. If you get stuck, ask on
   the issue or pull request instead of silently abandoning it.

## Branch, commit and pull request workflow

1. Fork the repository.
2. Create a branch from `main`:

   ```sh
   git checkout -b fix/bookmark-empty-state
   ```

   Branch prefixes: `fix/`, `feat/`, `docs/`, `test/`, `chore/`.
3. Make your change, run `flutter analyze` and `flutter test`.
4. Commit with a short, lowercase, human message that says what changed:

   ```text
   fix bookmark empty state
   add 20 aptitude questions
   update setup docs
   ```

5. Push to your fork and open a pull request against `main`. Fill in the PR
   template, link the issue (`Fixes #123`), and add screenshots or a short
   recording for any UI change.
6. CI must be green and a maintainer review is required before merge.
   Address review comments in the same branch; do not open a second PR for
   the same change.

### What reviewers check

- The change does what the issue asked — nothing more, nothing less.
- Tests and analysis pass; new behaviour is covered.
- No secrets, no fake numbers, no dishonest offline/login claims.
- User data (streak/XP/profile/progress) still survives updates.
- UI changes are responsive on a small phone screen and match the existing
  design language.

## CI and releases

- **CI runs on every pull request and push to `main`**: static analysis,
  tests and a debug APK build. It never publishes anything.
- **Releases are manual.** The release APK is built and published only when
  the maintainer explicitly starts the release workflow. Do not add
  auto-publish steps to CI, and do not bump the app version in a pull
  request unless the maintainer asks.
- **Release signing is fail-closed.** The release workflow refuses to
  build without the maintainer's signing secrets, so a debug-signed
  APK can never ship. Maintainer setup: `docs/RELEASE_SIGNING.md`.
- **Account isolation.** Local user data is tagged with the signed-in
  account's UID; signing in with a different account clears the
  previous account's local data before any cloud merge or upload.

## Reporting bugs

Use the bug report template and include: app version, Android version, device,
exact steps, expected vs actual behaviour, and a screenshot if it is visual.
For a wrong answer, use the question correction template and cite a source.

## License

By contributing, you agree that your contribution is licensed under the
[Apache License 2.0](LICENSE), the same license as the project.
