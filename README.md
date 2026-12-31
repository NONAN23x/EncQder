# EncQder

EncQder scans and creates QR codes offline on Android 7.0 and later. It needs no account and has no ads or analytics.

[Download the latest APK](https://github.com/NONAN23x/EncQder/releases/latest) · [Privacy](PRIVACY.md) · [Build and sign](docs/ANDROID_RELEASE.md)

## Using EncQder

**Scan** with the camera or share an image from another app. Private mode hides the save action. Batch mode saves each distinct camera scan until you leave the scanner or switch modes.

**Create** a code for text, a link, Wi-Fi access or a UPI payment. Preview it as you type, choose colors, add a PNG logo and export a PNG or SVG. EncQder checks a PNG rendering with the Android decoder before sharing.

**Find saved codes** by label, content, type or date. Pin favorites for quick access from the home screen widget. Swipe to remove a code and tap Undo to restore it. Long-press a code to select several for export or deletion.

## Moving to another phone

History stays on your device. Turn on **Settings → Encrypt history** to protect the local files. Android cloud backup is disabled.

Before uninstalling, clearing data or changing phones, export a backup from Settings. An encrypted `.encqder` backup needs a password of at least 12 characters. Keep it safe. There is no password reset. Plain JSON includes any saved Wi-Fi passwords.

Import accepts encrypted backups, JSON and legacy ZIP files. Each backup is limited to 10,000 entries and 10 MiB of JSON.

## Requirements

- Flutter 3.47 stable (Dart 3.12+)
- JDK 21
- Android SDK 36 with NDK 28.2 and CMake 3.22.1
- Android device or emulator running API 24 or newer

## Run locally

```bash
git clone https://github.com/NONAN23x/EncQder.git
cd EncQder
flutter pub get
flutter run
```

Run the local checks with the following commands.

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --coverage
GRADLE_OPTS=--enable-native-access=ALL-UNNAMED flutter build apk --debug
cd android
./gradlew :app:lintDebug
```

Flutter creates the local Gradle wrapper as part of the Android build, so run the APK build before invoking `./gradlew` in a fresh checkout.

See the [roadmap](ROADMAP.md) for upcoming work and the [release history](https://github.com/NONAN23x/EncQder/releases) for changes.

## License

No open-source license has been selected. Copyright remains with the repository owner.
