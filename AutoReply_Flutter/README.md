# Auto Reply (WhatAuto-style app in Flutter)

Auto-replies to WhatsApp, WhatsApp Business, Telegram, Messenger, Instagram,
Signal and Google Messages, **Android only**.

## How it works
Android won't let an app read another app's chats, so this app uses the same
trick WhatAuto does: a `NotificationListenerService` (Kotlin) reads incoming
message notifications and answers through the notification's own **Reply**
button. The Flutter UI saves your settings, and the native service uses them.

```
lib/main.dart            UI: Home / Rules / Log tabs
lib/rule_editor.dart     Add/edit a keyword rule
lib/models.dart          Config, rules, log entries
lib/native_bridge.dart   MethodChannel to Kotlin
android/.../AutoReplyService.kt  The auto-reply engine
android/.../MainActivity.kt      Channel handler + permission check
android/.../Store.kt             Shared storage (config, log, cooldowns)
android/app/src/main/AndroidManifest.xml  Registers the service
```

## Get the APK without installing Flutter (GitHub builds it)
1. Sign in at github.com (a free account works) and create a **new repository**.
2. On a computer, click **uploading an existing file** and drag in *everything*
   from this unzipped folder (including the `.github` folder), then **Commit**.
3. Open the **Actions** tab. The "Build APK" run starts on its own (or press
   **Run workflow**). It takes about 5–8 minutes.
4. When it shows a green tick, open the run and download **AutoReply-apk**
   under Artifacts. Unzip it to get `app-release.apk`.
5. Copy the APK to your phone and open it to install (allow "Install unknown apps").

## Setup (build it yourself)
1. Install Flutter and Android Studio (or the Android SDK).
2. Run `setup.sh` (macOS/Linux) or `setup.bat` (Windows). It runs
   `flutter create --org com.autoreply auto_reply` and copies these files in.
3. `cd auto_reply && flutter run` with your phone connected (USB debugging on).
4. In the app, tap **Grant access**, enable "Auto Reply", then go back and turn
   on the main switch.

Release APK: `flutter build apk --release` → `build/app/outputs/flutter-apk/`.

> If you create the project with a different `--org` or name, move the Kotlin
> files to the matching package folder and update their `package` line.

## Features
- Master on/off switch and per-app selection
- Default reply for any message, with a `{name}` placeholder
- Keyword rules: contains / exact / starts with / every message; first match wins, drag to reorder
- Reply delay, plus "reply once per contact every N minutes" so you don't spam people
- Option to skip or include group chats
- Log of every reply sent (or failed)

## Testing tips
- The chat must **not be open** on screen, or no notification appears.
- Notifications for the app must be on, and not set to "silent/minimised only".
- On Xiaomi, Oppo, Vivo, Samsung and similar phones, set battery to
  **Unrestricted / No restrictions** for Auto Reply, or the system may kill the listener.
- If replies stop after an update, toggle notification access off and on.
- Debug logs: `adb logcat -s AutoReplyService`

## Notes
- Each messaging app decides what goes in its notifications, so a WhatsApp
  update can change behaviour. The code reads both MessagingStyle and plain text.
- For Google Play publishing, apps that use notification access need a clear
  in-app disclosure, and Play reviews them.
