# NMT Launcher

One Android home screen, three modes: **Phone**, **Windows** and **Linux**.
Pick a mode on first launch and switch any time (Settings, the Start menu, or `mode windows` in the terminal).

![icon](docs/icon.png)

## Modes

| Mode | What you get |
|---|---|
| **Phone** | Big clock, date, greeting and weather · universal search bar · app suggestions · home grid · MoMo/USSD chips · to-do chip · glass dock · swipe up for the A–Z drawer (with letter scroller) · optional *Minimal* text-only style |
| **Windows** | Desktop icons (My device, Settings, Notes + your apps) · sticky note · taskbar with Start button, pinned apps, Wi‑Fi/battery tray, clock · Start menu (search, pinned, all apps, recommended, quick actions, user bar) · Quick settings panel · calendar panel |
| **Linux** | Top bar (Activities, clock, system menu) · left dock with running indicator · Activities overview with search · a working terminal: `help`, `ls`, `open whatsapp`, `neofetch`, `todo add …`, `momo`, `calc 15000*12`, `mode phone`, `sudo` 😄, Tab-completion and ↑ history |

## In-app updates (no uninstall)

Every build is re-signed with one stable key kept in **GitHub Secrets**, so new
versions install **over** the old app and keep your data. The build number becomes
the Android versionCode so the app can tell when a newer build exists.

Add these four repo secrets once (GitHub → Settings → Secrets and variables → Actions):
`ANDROID_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.
Until they're set, builds are debug-signed and can't update in place.

In the app: **Settings → Updates** (or the home long-press menu, search "update",
or `update` in the Linux terminal). It shows your version, checks GitHub, and offers
**Download & install**. Because the repo is private, paste a read-only **GitHub token**
once (stored only on the phone) so the app can reach releases. Allow "install unknown
apps" when Android asks the first time.

> One-time: the current build on your phone used a throwaway key, so install the next
> build once as a fresh install. From then on, updates are one tap.
>
> Keep the keystore file safe (back it up). If it's ever lost, future builds get a new
> signature and can't update in place — you'd have to uninstall/reinstall once more.

## NMT Connect — open your phone from your PC

The launcher runs a small, PIN-protected web server on the phone. On the same Wi‑Fi,
open the link in any PC browser and type the PIN — no app needed on the PC.

From the computer you can:
- Browse, **download and upload** files (needs All‑files access, granted in-app)
- See your installed apps and **open one on the phone**
- **Copy text** between phone and PC (clipboard both ways)
- See device info and battery
- **Ring the phone** to find it

Open it from: Settings → Connect to PC, the home long‑press menu, the Windows Start
menu, the search bar ("pc"/"connect"), or type `connect` in the Linux terminal.

**Live screen + control:** the Screen tab mirrors your phone and turns mouse/keyboard
into taps, swipes, scrolling and typing (via the accessibility service), so you can run
WhatsApp, Instagram or the dialer from the PC. Default view is a light MJPEG stream;
tick **High quality (beta)** for an H.264/WebCodecs stream (needs a recent Chrome/Edge;
falls back to MJPEG automatically). While Connect is on, the launcher keeps the process
alive in the background and keeps the screen awake so the mirror doesn't black out.

**Security:** binds to your LAN only; every request needs a token obtained with the
6‑digit PIN shown on the phone; auth is rate‑limited (locks for a minute after 5 wrong
tries); nothing is exposed until you start it. Use it only on Wi‑Fi you trust and turn
it off when done. It stops when you toggle it off or leave Wi‑Fi. (Keeping the launcher
in the foreground keeps it alive; a background foreground-service is a v2 idea.)

## Features in every mode

- Universal search: apps, contacts, calculator, Android settings, NMT tools, USSD codes, web
- Long-press any app: open, add to home/dock/desktop/taskbar, **lock**, **hide**, app info, uninstall
- **Locked apps**: fingerprint/face or NMT PIN to open
- **Hidden apps vault**: protected by PIN/fingerprint
- **Focus mode**: block chosen apps for 15–120 min; ending early needs your PIN
- **Screen time**: today's time per app
- Smart suggestions by time of day and usage
- Weather (Open-Meteo, no API key), city changeable
- Notes & to-do list
- **MoMo/USSD quick codes** (`*182#` built in, add your own)
- Gestures: swipe down → notifications, double-tap → lock (via accessibility), long-press → home menu
- Themes: dark/light, 8 accent colors, NMT wallpapers per mode, phone wallpaper, or your own photo
- Fonts, grid columns, icon size
- English and **Kinyarwanda**
- Backup/restore of your layout (copy/paste JSON)
- Home button closes menus; Back never exits the launcher

## Build the APK

### Option A — GitHub builds it for you (no PC setup)

1. Create a new GitHub repo (e.g. `nmt-launcher`) and upload this folder's contents.
2. GitHub Actions runs `.github/workflows/build-apk.yml` automatically.
3. Open the repo's **Releases** on your phone → download `app-release.apk` → install.

### Option B — On your laptop

```bash
cd nmt_launcher
flutter create --platforms=android --org com.nmt --project-name nmt_launcher .
flutter pub get
flutter run            # phone connected with USB debugging
# or
flutter build apk --release
```

`flutter create .` only adds the missing Gradle files for *your* Flutter version — it does not overwrite the NMT files.

Easiest: run `build.bat` (Windows) or `bash build.sh` (Linux/Kali) — they run the exact commands above.

Needs Flutter **3.22 or newer** and **Java 21** (`flutter doctor` shows both). Java 17 can crash Android lint on new Flutter versions.

## Troubleshooting (errors you might see)

| Error | Fix |
|---|---|
| `ClassNotFoundException: com.example.nmt_launcher.MainActivity` or two MainActivity files | You ran `flutter create` without the flags. Delete `android/app/build.gradle*` and `android/app/src/main/kotlin/com/example`, then run the command exactly as above. |
| `Android Gradle plugin requires Java 17` or `lintVitalAnalyzeRelease … List.removeLast()` | Install JDK 21 and run `flutter config --jdk-dir <path-to-jdk21>`. |
| `The method 'PopScope' isn't defined` / `switch expression` errors | Flutter is too old → `flutter upgrade`. |
| `minSdkVersion 21 cannot be smaller than version 24` | In `android/app/build.gradle(.kts)` set `minSdk = 24`. |
| `Could not resolve all dependencies` / timeouts | Network problem during Gradle download → run the build again. |
| Phone says **Restricted setting** when turning on Accessibility | App info → NMT Launcher → ⋮ → *Allow restricted settings* (Android 13+, apps installed from an APK). |
| "Phone wallpaper" shows black | Some devices' renderers don't support transparent apps — pick *NMT theme* or *My photo* in Settings → Wallpaper. |
| Swipe-down doesn't open notifications | A few phones (some Samsung/Tecno builds) block this shortcut; use the normal status bar. |

## First run on the phone

1. Pick a mode → Android asks for the default home app → choose **NMT Launcher**.
2. Long-press any app → *Lock app* or *Hide app* → you'll be asked to create a PIN.
3. Optional permissions (NMT asks only when needed):
   - **Usage access** → Screen time
   - **Contacts** → contact search
   - **Phone** → one-tap USSD (otherwise the dialer opens with the code ready)
   - **Accessibility → NMT Launcher** → double-tap to lock

> Each GitHub build is signed with a fresh debug key, so to update you may need to uninstall first.
> For a fixed signature, add your own release keystore later.

## Project structure

```
lib/
  main.dart                 app + mode switching
  core/                     state & settings, native bridge, i18n (EN/RW), calculator, weather
  widgets/                  app icons, long-press menu, PIN/fingerprint, search, notes, MoMo, wallpapers
  screens/
    mode_picker.dart        first screen (choose Phone / Windows / Linux)
    phone/phone_home.dart   phone home + A–Z drawer
    windows/windows_home.dart  desktop, taskbar, Start menu, quick settings
    linux/linux_home.dart   top bar, dock, Activities, windows
    linux/terminal.dart     the terminal and its commands
    settings_screen.dart, focus_screen.dart, screen_time.dart, vault_screen.dart, routes.dart
android/app/src/main/
  kotlin/.../MainActivity.kt          apps, launching, settings, USSD, usage stats, contacts, device info
  kotlin/.../NmtAccessibilityService.kt   double-tap to lock
  AndroidManifest.xml                 HOME intent, permissions, package visibility
```

## Next (v2 ideas)

- Real Android widgets (clock/music/calendar widgets from other apps)
- Icon packs
- Cloud backup of layout (Supabase)
- Theme store
- Calendar events on the home screen
- Draggable/resizable windows in Linux and Windows modes

<!-- build trigger: stable signing enabled -->
