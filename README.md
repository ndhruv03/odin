# Odin

Odin is an Android assistant built with Flutter. You talk to an OpenAI-compatible model in **Chat** mode, or switch to **Agent** mode so Odin can read the screen and operate apps after you confirm sensitive actions.

The model never talks to Android APIs directly. The phone UI sends your request to the assistant core, the core asks the model, then Odin validates the reply and runs only allowed actions.

- App name: **Odin**
- Android package: `com.orailnoor.privateagent`
- Minimum Android: 8.0 (API 26)
- Current version: 1.0.2

## What Odin can do

- Chat with a cloud or local model
- Speak and listen with the microphone
- Open apps, look up contacts, place calls, and open an SMS or email composer
- Set alarms and timers, and change volume or brightness
- Read the current screen and run multi-step tasks through Accessibility
- Replay saved automation skills
- Keep chats, skills, and task traces encrypted on the phone

Chat mode answers in text and does not control the phone. Agent mode can run device actions. Multi-step work such as “open YouTube and search for cats” uses screen automation.

## Architecture

```text
Phone UI  →  Assistant core  →  LLM adapter  →  model
                 ↓
         validate / confirm
                 ↓
         controlled action layer  →  Android APIs
```

| Layer | Role |
| --- | --- |
| Phone UI | Chat, Agent mode, voice, settings, memory, confirmations |
| Assistant core | Builds bounded prompts, keeps a short in-memory history, parses replies |
| LLM adapter | Talks to any OpenAI-compatible server. Swap the adapter without changing the UI or actions |
| Action policy | Allowlists actions. Chat mode never executes them |
| Action layer | Opens apps, contacts, calls, SMS/email composers, alarms, volume, brightness, and Accessibility gestures |

Main code:

- `lib/core/` — assistant core, prompts, context budget, memory policy, LLM adapter
- `lib/services/` — model client, action policy, screen automation, encrypted storage
- `lib/screens/` — onboarding, home, settings, memory, task history
- `android/app/src/main/kotlin/` — Accessibility service and method channels

Each model call gets a short recent context, not the full stored history: the last 8 turns, clipped to 500 characters each, and about 1,800 characters of screen text during a task.

## Install and first run

1. Install the APK on Android 8.0 or newer.
2. Open Odin and finish onboarding.
3. Grant the permissions you want to use: microphone, notifications, contacts, and phone.
4. Enable **Odin Screen Control** in Android Accessibility Settings. Agent mode needs this to read the screen and tap, type, or scroll.
5. Choose a model provider and save the settings.

### Restricted setting

If Android blocks Accessibility for a sideloaded APK:

1. Open **Settings → Apps → Odin**.
2. Open the three-dot menu.
3. Tap **Allow restricted settings**.
4. Enable **Odin Screen Control**.

You can also open Screen Control and app permissions later from Odin’s Settings screen.

## Choose a model

Odin talks to OpenAI-compatible APIs. Cloud providers need an API key and HTTPS. Local servers can run without a key.

| Provider | Typical base URL | API key |
| --- | --- | --- |
| DeepSeek | `https://api.deepseek.com` | Required |
| Groq | `https://api.groq.com/openai/v1` | Required |
| NVIDIA | `https://integrate.api.nvidia.com/v1` | Required |
| Custom cloud | Your HTTPS endpoint | Required |
| Ollama on this phone | `http://127.0.0.1:11434/v1` | Optional |
| LM Studio on this phone | `http://127.0.0.1:1234/v1` | Optional |
| Ollama or LM Studio on your LAN | `http://<computer-ip>:11434/v1` | Optional |

HTTP is allowed only for localhost and private LAN addresses. Public HTTP URLs are rejected.

For a local model:

1. Start Ollama or LM Studio on the phone or on a computer on the same network.
2. In Odin, pick **Ollama** or **Local**.
3. Set the base URL and model name, then save.

The home screen shows whether the current model is local or cloud, and whether Screen Control is on.

## Use Odin

### Chat mode

Use Chat for questions, writing, and explanations. Odin will not open apps or tap the screen in this mode.

### Agent mode

Use Agent when you want Odin to operate the phone. Examples:

- `Open YouTube`
- `Call Mom`
- `What's on my screen?`
- `Open YouTube and search for cats`

Sensitive actions ask for confirmation first:

- Calls, SMS, contacts, email, and URLs
- Launching an app by package name
- Starting a multi-step task
- Taps whose labels look like send, pay, delete, allow, install, confirm, purchase, buy, transfer, password, submit, or grant

SMS and email open the system composer. You still send the message yourself.

### Voice

Tap the microphone to speak a request. Odin can read replies aloud.

### Memory

Open **Memory** from the drawer or from **Settings → Memory and privacy**. You can review counts and delete:

- Saved chats
- Saved skills
- Task records

Odin keeps up to 30 chats, 40 messages per chat, 40 skills, and 80 task records, and drops items older than 30 days.

### Settings

Settings covers the model provider, appearance, Screen Control, permissions, stored data, and task history. The floating overlay is currently turned off.

## Privacy

- Cloud models receive the prompts and screen text needed for a task.
- Local servers keep that traffic on the device or LAN you configure.
- API keys are stored in Android secure storage.
- Chats, skills, and task traces are encrypted on the phone.
- Android backup is disabled for this app.
- Screen text is redacted for password fields, card-like numbers, and one-time codes before it is sent to the model.
- Screen Control can read and operate other apps while it is enabled. Turn it off in Accessibility Settings when you are done.
- Sensitive actions wait for your confirmation.

## Permissions

| Permission | Why Odin asks |
| --- | --- |
| Internet | Talk to the model server |
| Microphone | Voice commands |
| Notifications | Task progress |
| Contacts | Look up names for calls and messages |
| Phone | Place calls |
| SMS | Open the SMS composer |
| Accessibility | Read the screen and perform Agent gestures |
| Query installed apps | Find and open apps by name |

## Development

### Prerequisites

- Flutter 3.50 or newer, with Dart 3.10 or newer
- JDK 17
- Android SDK with platform 36, build-tools 36, and NDK 28.2
- Gradle 9.5, Android Gradle Plugin 9.3.3, and Kotlin 2.4.20 (already set in this repo)
- An Android device or emulator on API 26 or newer

Confirm the toolchain:

```bash
flutter doctor
```

Install packages from the project root:

```bash
flutter pub get
```

### Run the app

```bash
flutter run
```

### Run tests

```bash
flutter test
```

Run a single file:

```bash
flutter test test/privacy_and_local_test.dart
```

Static analysis:

```bash
flutter analyze
```

### Build the APK

Release APK:

```bash
flutter build apk --release
```

The universal APK is written to:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Architecture-specific APKs:

```bash
flutter build apk --release --split-per-abi
```

Those files are written next to the universal APK as `app-armeabi-v7a-release.apk`, `app-arm64-v8a-release.apk`, and `app-x86_64-release.apk`.

The current release build is signed with the debug keystore, which is enough for sideloading and local testing. Install it with:

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## License

This project is open-source and available for modification.
