# Build PixelUnion Family (Android APK)

This document records how the family Android app was built on Windows, and how to rebuild it.

PixelUnion Family is a separate Android app from the Play Store PixelUnion client:

| App | Launcher name | Package name |
| --- | --- | --- |
| PixelUnion (Play Store) | PixelUnion | `app.pixelunion.immich` |
| This fork | PixelUnion Family | `app.pixelunion.family` |

Because the package names differ, both apps can be installed on the same phone.

## What was built

On 31 December 2026 the release APK was rebuilt with the next family version:

- Output: `mobile/build/app/outputs/flutter-apk/app-release.apk`
- Also copied to: `mobile/build/app/outputs/apk/release/app-release.apk`
- Version name: `3.4.3-pu4-f2`
- `versionCode`: `2` (the first family package build used `1`)
- Package: `app.pixelunion.family`
- Launcher name: `PixelUnion Family`
- Signing: Android debug key, because this checkout has no `mobile/android/key.jks`

Version names keep the PixelUnion base visible: `3.4.3-pu4-f1`, then `f2`, `f3`. `versionCode` rises by 1 on each installable build.

`aapt dump badging` on the rebuilt APK reported `package: name='app.pixelunion.family' versionCode='2' versionName='3.4.3-pu4-f2'` and `application-label:'PixelUnion Family'`.

## Prerequisites used

These were already on the machine. Large SDKs were not downloaded as part of the build.

| Tool | Location / version |
| --- | --- |
| Flutter | `C:\Users\eolet\Downloads\apps\flutter-sdk\flutter` — **3.47.2** |
| Android SDK | `C:\Users\eolet\AppData\Local\Android\sdk` |
| Android NDK | `28.2.13676358` (the version Flutter 3.47.2 expects) |
| JDK for Gradle | `C:\Program Files\Eclipse Adoptium\jdk-21.0.13.10002-hotspot` (set in `mobile/android/gradle.properties`) |
| Rust | rustup toolchain **1.99.1**, with Android targets `aarch64-linux-android`, `armv7-linux-androideabi`, `x86_64-linux-android` |
| Cargo / rustup | `C:\Users\eolet\.cargo\bin` |

`mobile/android/local.properties` points at that Flutter SDK and Android SDK.

`flutter doctor` reported missing Android cmdline-tools. The APK build still succeeded. Gradle installed Android SDK Platform 33 and CMake 3.22.1 during the first release build.

The checkout path contains a space (`GitHub AOSF`). The vendored `native_toolchain_rust` parser already accepts Cargo dep-info paths with escaped spaces, so a drive mapping is not required.

## Commands

In PowerShell, from the repository root:

```powershell
$env:PATH = "C:\Users\eolet\.cargo\bin;C:\Users\eolet\Downloads\apps\flutter-sdk\flutter\bin;C:\Users\eolet\AppData\Local\Android\sdk\platform-tools;" + $env:PATH
$env:ANDROID_HOME = "C:\Users\eolet\AppData\Local\Android\sdk"
$env:ANDROID_SDK_ROOT = "C:\Users\eolet\AppData\Local\Android\sdk"
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.10002-hotspot"

cd mobile
flutter pub get
flutter build apk --release
```

`flutter pub get` resolves Dart packages. `flutter build apk --release` compiles the Flutter app, builds the Rust `native_core` library for Android, runs Gradle `assembleRelease`, and writes the APK.

The first release build took about 40 minutes. Later builds reuse Gradle, Flutter, and Rust caches and should be faster.

## Check the APK

```powershell
$apk = "mobile\build\app\outputs\flutter-apk\app-release.apk"
& "$env:ANDROID_HOME\build-tools\36.1.0\aapt.exe" dump badging $apk | Select-String "package:|application-label:"
```

Expect:

```text
package: name='app.pixelunion.family' versionCode='2' versionName='3.4.3-pu4-f2' ...
application-label:'PixelUnion Family'
```

Install by copying the APK to the phone and opening it, or with `adb install -r` once a device is connected.

## Notes

- Release builds without `mobile/android/key.jks` are signed with the debug key. That is enough to sideload. It is not a Play Store signing key.
- Debug builds use package `app.pixelunion.family.debug` and launcher name `PixelUnion Family Debug`.
- PixelUnion login still returns through the `app.immich` URL scheme, because the hosted PixelUnion servers already redirect there. If both PixelUnion and PixelUnion Family are installed, Android may ask which app should handle that login callback. Choose **PixelUnion Family**.
- The Kotlin namespace stays `app.alextran.immich`. Android install identity is the `applicationId`, which is `app.pixelunion.family`.
