# Odin

Odin is an Android assistant built with Flutter. Chat mode talks to an OpenAI-compatible model. Agent mode can read the screen through Android Accessibility and carry out multi-step tasks after you confirm sensitive actions.

## Capabilities

- Chat with a cloud or local model
- Voice commands
- Agent actions such as opening apps, looking up contacts, placing calls, and opening an SMS composer
- Multi-step screen automation with Accessibility
- Local model servers such as Ollama or LM Studio on this phone or your LAN

## Setup

1. Install the APK on Android 8.0 (API 26) or newer.
2. Choose a cloud provider or a local server.
3. For a local model, run Ollama or LM Studio and use a URL such as `http://127.0.0.1:11434/v1`.
4. Enable **Odin Screen Control** in Android Accessibility Settings.

### Restricted setting

If Android blocks Accessibility for a sideloaded APK:

1. Open **Settings → Apps → Odin**.
2. Open the three-dot menu.
3. Tap **Allow restricted settings**.
4. Enable **Odin Screen Control**.

## Privacy notes

- Cloud models receive the prompts and screen text needed for a task.
- Local servers keep that traffic on the device or LAN you configure.
- Sensitive actions ask for confirmation.
- Screen Control can read and operate other apps while it is enabled.
- Chats, skills, and task traces stay encrypted on the phone, with automatic size and age limits.
- Each model call receives a short recent context, not the full stored history.

## License

This project is open-source and available for modification.
