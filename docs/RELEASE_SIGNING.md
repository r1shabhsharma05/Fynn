# Release signing — maintainer setup (one time)

Release APKs must be signed with one stable keystore. Without it,
Android refuses in-place updates (users must uninstall and lose
progress) and the signing SHA-1 changes every release, breaking
Google sign-in. The release workflow therefore **fails closed**:
if the signing secrets below are missing, it stops instead of
publishing a debug-signed APK.

## 1. Create the keystore (on your own machine, never in the repo)

```bash
keytool -genkeypair -v \
  -keystore fynn-release.jks \
  -alias fynn \
  -keyalg RSA -keysize 2048 -validity 10000
```

Choose strong store and key passwords and keep them in a password
manager. **Back up `fynn-release.jks` in at least two places**
(password manager attachment + offline drive). If this file or its
passwords are lost, no future APK can ever update the installed app
— every user would have to uninstall and lose their progress.

Never commit the keystore, its passwords, or its base64 form to any
repository, chat, or issue.

## 2. Add the GitHub Actions secrets

Repo → Settings → Secrets and variables → Actions → New repository
secret, four secrets:

| Secret | Value |
| --- | --- |
| `RELEASE_KEYSTORE_BASE64` | base64 of the keystore file (command below) |
| `RELEASE_STORE_PASSWORD` | keystore password from step 1 |
| `RELEASE_KEY_ALIAS` | `fynn` (the alias from step 1) |
| `RELEASE_KEY_PASSWORD` | key password from step 1 |

Base64 command (copies nothing to the repo; paste straight into the
secret field):

```bash
# Linux
base64 -w0 fynn-release.jks
# macOS
base64 -i fynn-release.jks | tr -d '\n'
# Windows PowerShell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("fynn-release.jks"))
```

## 3. Register the release SHA-1 with Firebase

Google sign-in checks the signing certificate. Print it and add it
in Firebase console → Project settings → Your apps → Android app →
Add fingerprint (see `docs/FIREBASE_SETUP.md`):

```bash
keytool -list -v -keystore fynn-release.jks -alias fynn
```

Copy the `SHA1:` line into Firebase.

## 4. First properly signed release

Old APKs were debug-signed with a throwaway CI key, so the first
release-signed APK **cannot update over them** — Android will refuse
and users must uninstall once, then install the new APK. Progress
saved in cloud backup restores after sign-in; offline-only progress
on the phone is lost on uninstall, so announce this clearly with
that release. Every release after that updates in place as long as
the same keystore signs it.

## How it works in CI

`release.yml` checks the four secrets, decodes the keystore into the
runner temp folder, and `tool/ci/prepare_android.py` points the
release build type at it via `FYNN_RELEASE_*` environment variables.
Normal CI debug builds need no secrets and are unaffected.
