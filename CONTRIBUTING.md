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

New here? Start with a
[good first issue](https://github.com/r1shabhsharma05/Fynn/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22).
Comment on the issue before you start so two people do not build the same
thing. If nobody replies within a few days, open the pull request anyway and
link the issue.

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

You do **not** need Firebase to develop Fynn. Without configuration the app
runs fully on-device; Google sign-in and cloud backup simply stay
unavailable. To test backup against your own Firebase project, follow
[docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md) and pass values with
`--dart-define`. Never commit your Firebase files.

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
