#!/usr/bin/env python3
"""Patch the generated android/ folder for Fynn CI and release builds.

The android/ platform folder is generated with
`flutter create --platforms=android .` and is not committed. This script
applies every patch the app needs on top of the Flutter template, so CI,
release builds and local builds all share one definition:

- compileSdk 37 + core library desugaring (flutter_local_notifications)
- legacy JNI packaging so the APK fits the landing host file-size limit
- app label "Fynn" and package name com.rishabhsharma.fynn
- voice mock + notification permissions and receivers in the manifest
- release signing from env (FYNN_RELEASE_KEYSTORE + passwords) when
  present; without it the template debug signing stays, which is
  fine for CI debug builds but must never ship as a release — the
  release workflow fails closed when the secrets are missing

Run from the repository root after `flutter create --platforms=android .`.
Fails loudly if the Flutter template changes shape.
"""
import os
import pathlib
import shutil
import sys


def patch_gradle() -> None:
    p = pathlib.Path("android/app/build.gradle.kts")
    s = p.read_text()
    # flutter_local_notifications needs compileSdk 37 (its AAR declares
    # minCompileSdk 37) and core library desugaring for java.time APIs.
    s = s.replace("compileSdk = flutter.compileSdkVersion", "compileSdk = 37")
    s = s.replace(
        "targetCompatibility = JavaVersion.VERSION_17\n    }",
        "targetCompatibility = JavaVersion.VERSION_17\n"
        "        isCoreLibraryDesugaringEnabled = true\n    }",
    )
    # Compress native libs in the APK so it fits the landing host's
    # per-file size limit (libflutter+libapp are large stored uncompressed).
    s = s.replace(
        "    buildTypes {",
        "    packaging { jniLibs { useLegacyPackaging = true } }\n    buildTypes {",
        1,
    )
    # Package name: applicationId + namespace.
    old, new = "com.example.fynn_placement_prep", "com.rishabhsharma.fynn"
    assert old in s, "package id not found in build.gradle.kts"
    s = s.replace(old, new)
    s = patch_release_signing(s)
    assert "useLegacyPackaging = true" in s, "packaging block not added"
    assert "compileSdk = 37" in s, "compileSdk line not found"
    assert "isCoreLibraryDesugaringEnabled = true" in s, "compileOptions block not found"
    s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")\n}\n'
    p.write_text(s)
    print("patched android/app/build.gradle.kts")


SIGNING_ENV = (
    "FYNN_RELEASE_KEYSTORE",
    "FYNN_RELEASE_STORE_PASSWORD",
    "FYNN_RELEASE_KEY_ALIAS",
    "FYNN_RELEASE_KEY_PASSWORD",
)


def patch_release_signing(s: str) -> str:
    """Point the release build type at a real keystore from env.

    No env = template debug signing (CI debug builds only). Partial
    env is a hard failure: a half-configured release must never
    silently fall back to the ephemeral debug key.
    """
    values = {name: os.environ.get(name, "") for name in SIGNING_ENV}
    if not any(values.values()):
        print("no release signing env; keeping template debug signing")
        return s
    missing = [name for name, value in values.items() if not value]
    assert not missing, f"release signing env incomplete, missing: {missing}"
    assert pathlib.Path(values["FYNN_RELEASE_KEYSTORE"]).is_file(), (
        "FYNN_RELEASE_KEYSTORE does not point at a file"
    )
    debug_line = 'signingConfig = signingConfigs.getByName("debug")'
    assert debug_line in s, "template release signing line not found"
    signing_block = (
        "    signingConfigs {\n"
        '        create("release") {\n'
        '            storeFile = file(System.getenv("FYNN_RELEASE_KEYSTORE"))\n'
        '            storePassword = System.getenv("FYNN_RELEASE_STORE_PASSWORD")\n'
        '            keyAlias = System.getenv("FYNN_RELEASE_KEY_ALIAS")\n'
        '            keyPassword = System.getenv("FYNN_RELEASE_KEY_PASSWORD")\n'
        "        }\n"
        "    }\n"
    )
    s = s.replace("    buildTypes {", signing_block + "    buildTypes {", 1)
    s = s.replace(
        debug_line, 'signingConfig = signingConfigs.getByName("release")'
    )
    assert 'getByName("release")' in s, "release signing not applied"
    print("release signing configured from env keystore")
    return s


def patch_main_activity() -> None:
    old, new = "com.example.fynn_placement_prep", "com.rishabhsharma.fynn"
    src = pathlib.Path("android/app/src/main/kotlin/com/example/fynn_placement_prep")
    assert src.is_dir(), "MainActivity dir not found"
    dst = pathlib.Path("android/app/src/main/kotlin/com/rishabhsharma/fynn")
    dst.mkdir(parents=True, exist_ok=True)
    for f in src.iterdir():
        f.write_text(f.read_text().replace(f"package {old}", f"package {new}"))
        shutil.move(str(f), str(dst / f.name))
    shutil.rmtree("android/app/src/main/kotlin/com/example")
    print("package renamed to", new)


def patch_manifest() -> None:
    p = pathlib.Path("android/app/src/main/AndroidManifest.xml")
    s = p.read_text()
    # The generated label is the project name; the launcher shows "Fynn".
    assert 'android:label="fynn_placement_prep"' in s, "label line not found"
    s = s.replace('android:label="fynn_placement_prep"', 'android:label="Fynn"')
    # Voice mock (speech_to_text) + notifications that survive reboot.
    perms = (
        '    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n'
        '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
        '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n'
        "    <queries>\n"
        "        <intent>\n"
        '            <action android:name="android.speech.RecognitionService" />\n'
        "        </intent>\n"
        "    </queries>\n"
    )
    assert "<application" in s and "RECORD_AUDIO" not in s
    s = s.replace("    <application", perms + "    <application", 1)
    receivers = (
        '        <receiver android:exported="false"'
        ' android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />\n'
        '        <receiver android:exported="false"'
        ' android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
        "            <intent-filter>\n"
        '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
        '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
        '                <action android:name="android.intent.action.QUICKBOOT_POWERON" />\n'
        '                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>\n'
        "            </intent-filter>\n"
        "        </receiver>\n"
    )
    assert "</application>" in s
    s = s.replace("    </application>", receivers + "    </application>", 1)
    p.write_text(s)
    print("manifest patched: label, voice, notifications")


def main() -> int:
    if not pathlib.Path("android/app/build.gradle.kts").exists():
        print("android/ not found. Run: flutter create --platforms=android .",
              file=sys.stderr)
        return 1
    patch_gradle()
    patch_main_activity()
    patch_manifest()
    return 0


if __name__ == "__main__":
    sys.exit(main())
