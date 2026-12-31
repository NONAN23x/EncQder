# EncQder Privacy Notice

Updated December 24, 2026

EncQder is an offline-first Android application. It has no accounts, advertising, analytics, tracking SDKs, or developer-operated backend, and it does not make app-originated network requests.

## Data EncQder handles

EncQder may store the following on the device:

- QR payloads that you generate, scan, or import
- User-provided labels and pinned status
- Creation timestamps and whether an item was generated, scanned, or imported
- QR content type and UPI suggestion preferences
- Appearance, startup, scanner and QR export preferences, including colors and image size

History starts as plaintext JSON in the app-private documents directory. Turning on Encrypt history protects local history and recovery files with AES-GCM using a key held in Android secure storage. The app can read this content while open. Turning off encryption writes plain JSON again. Previously exported files are independent of this setting.

Normal scans require you to tap Save. Private scan hides the save action. Batch mode automatically saves camera detections until you switch modes or leave the scanner. Wi-Fi previews hide credentials, but the actual QR image, copied payload and exported files can contain the password.

## Camera and images

Camera access is used only while scanning QR codes. Camera frames are analyzed on-device and are not uploaded by EncQder. Images selected through Android's system picker are also analyzed on-device. Images shared into EncQder may be copied temporarily into its private cache for decoding. EncQder does not retain the source camera frame or selected image as part of history.

## User-initiated sharing and external apps

EncQder can, only after a user action:

- Open an HTTP, HTTPS, or UPI destination in another installed app
- Share text or a generated QR image through Android's share sheet
- Save a generated QR image to the gallery
- Import or export a history backup through Android's file interface

Once content is handed to another app or saved outside EncQder's private directory, that destination's privacy practices and retention rules apply.

## Backup and retention

Android cloud backup is disabled for EncQder. Uninstalling the app or clearing its data normally removes app-private history and preferences. Manual backups and gallery images remain wherever the user saved them and must be deleted separately.

An encrypted backup uses a password you choose. You need that password to restore it, including on another device. Plain JSON exports include the saved content without encryption.

History can be deleted inside EncQder. A previous version can remain in the local recovery copy after individual deletions. Delete all history removes local recovery copies. A corrupt history file may be quarantined in the app-private directory to support recovery; it remains local and is removed when app data is cleared or the app is uninstalled.

## Android permissions

- `CAMERA` enables QR scanning.
- `WRITE_EXTERNAL_STORAGE` is declared only for Android 10/API 29 and older for compatible gallery saves.
- Debug and profile builds include `INTERNET` for Flutter development tools. The release manifest does not request Internet access.

## Changes and contact

Material changes to this notice will be committed to this repository with an updated effective date. Questions or privacy concerns can be filed through the repository's [GitHub issue tracker](https://github.com/NONAN23x/EncQder/issues).
