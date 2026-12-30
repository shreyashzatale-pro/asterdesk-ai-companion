# AsterDesk AI Companion

![AsterDesk AI Companion — project cover](portfolio-cover.svg)

[Developer portfolio](https://github.com/shreyashzatale-pro) · [All projects](https://github.com/shreyashzatale-pro?tab=repositories)

**Version 5.4 · Native macOS desktop companion + Android continuity prototype**

AsterDesk is an original, independently implemented animated assistant for Apple Silicon Macs. It combines illustrated characters, optional local AI, speech, local screen context, and a paired Android companion. This repository is the consolidated source tree: the previous patch installers are already integrated.

![Illustrated desktop companion concept](docs/design-preview.png)

*Earlier design preview, not a screenshot of a verified 5.4 installation.*

> **Development preview:** Native macOS compilation, device permissions, real neural voice quality, graphics and battery performance must be verified on actual hardware. No claim of production readiness, unlimited resources, real emotions, or guaranteed correct answers.

## Characters

| Aster | Nova | Mira | Lyra |
|---|---|---|---|
| ![Aster](macos/Resources/aster.png) | ![Nova](macos/Resources/nova.png) | ![Mira](macos/Resources/mira.png) | ![Lyra](macos/Resources/lyra.png) |
| Warm and playful | Bright and composed | Energetic and helpful | Calm and thoughtful |

All four are fictional characters. Detailed artwork uses animated poses and gesture/sprite sheets; the alternate procedural 3D view is deliberately stylized. These are not high-detail photorealistic full-body 3D rigs.

## What is included

- Floating native companion, adjustable size, animated travel and window-edge perching, mouse interaction, simulated facial/body expressions and character switching.
- Hands-free conversations, typed chat, speech recognition, installed macOS voices, optional offline Kokoro and expressive Qwen3-TTS voices, approximate lip synchronization and language-dependent captions.
- Optional Apple on-device language model, local Ollama text/vision models and separately approved OpenAI text API mode. Basic offline replies require no model.
- Local on-demand screen text/vision and optional ambient screen cues. Optional camera cues do not establish a person's emotional state.
- Bounded desktop operations and a separately enabled autonomous desktop agent, limited to supported window/app behaviors. Sensitive actions require confirmation, and system permissions cannot be bypassed.
- Thermal-aware quality adjustment, sleep mode, menu bar controls, and a Desktop/Dock toggle launcher.
- Native Android Java companion, overlay, system speech, optional screen sharing, encrypted authenticated LAN bridge and a bounded shared local conversation journal.

## Requirements

| Component | Requirements |
|---|---|
| Mac | Apple Silicon (M1–M4 or newer), macOS 13+ deployment target, Apple Command Line Tools |
| Best local AI | Supported macOS/Apple Intelligence, or a local Ollama model |
| Neural speech | Python 3.12 recommended; optional internet download from upstream model publishers |
| Android | Android 8.0+ declared minimum; actual overlay and speech support vary by device |
| Android build | JDK 17+ and Android SDK platform 35 / build-tools 35.0.0 |
| Bridge | Python 3, OpenSSL, a trusted local Wi-Fi network, awake Mac |

The optional Apple Foundation Models path needs macOS 26+ and a compatible SDK/device with the system model enabled. The project was designed for a MacBook Air M4 but has not been independently tested on every device or macOS release.

## Quick start: Mac

Extract or clone the repository, open Terminal in its root directory, and run:

```bash
bash Install.command
```

The installer builds a native app, ad-hoc signs it locally and runs self-tests before replacing any existing AsterDesk installation. If Apple's Command Line Tools are missing, complete the offered installation and run the command again. Read all macOS permission prompts and grant only what you want. It installs into `~/Applications/AsterDesk.app`; use AsterDesk Toggle on the Desktop or drag the launcher to the Dock. No Terminal is needed for ordinary use.

To compile and run the native self-tests without installing or launching the app:

```bash
bash Install.command --check-only
```

Optional features are enabled through the character's menu. For new installs, ambient screen awareness, Mac actions and autonomous desktop controls default to off; this public-repository change leaves explicit controls available. Camera, microphone, screen recording and Accessibility permissions remain under macOS control.

### Optional offline AI and speech

The default installation works in basic mode without downloading gigabytes of weights. If no Apple system model is available, install Ollama from its [official distribution](https://ollama.com/) and run an optional model setup:

```bash
bash macos/Setup-Local-AI.command qwen3:4b
bash macos/Setup-Vision.command
```

These are separate optional downloads. The text and vision models take several GB. Do not redownload them if already installed.

For better speech, choose one or both local voice runtimes:

```bash
bash macos/voice/SetupVoiceRuntime.command
bash macos/voice/Setup-ExpressiveVoice.command
```

The expressive model is approximately 2.31 GB plus dependencies and temporary space; keep at least 8 GB free before its setup. Both installers use private Python environments and perform a WAV generation check. First inference can be slow; the app falls back to lighter or installed system voices when needed. Expressive multilingual support is model-dependent; Hindi may use the lighter model, and unsupported languages use installed voices. Inference performance and voice naturalness are not guaranteed.

After a spoken reply, check the selected engine:

```bash
defaults read com.shreyash.asterdesk lastVoiceEngine53
```

Online mode is optional: provide your own valid API credentials in the app (never commit them). An API plan may have separate charges and limits; a ChatGPT subscription does not supply API credit. The online text path sends the explicit latest text and character instructions, not the captured screen, camera or stored journal.

## Android and shared memory

Build a local APK:

```bash
bash android/build-android.sh
```

The script creates its own signing identity in your home directory if one does not exist. Keep that key private. The output is `android/AsterDesk-Mobile-local.apk`; install it by transferring the APK to your Android phone and approving the installer as appropriate. Different signing identities cannot update one another's APK. Do not upload a key or a paired-device secret to GitHub.

On the Mac, after installing the native app:

```bash
bash bridge/Install-Continuity.command
bash bridge/Start-Continuity.command
```

This starts a private, TLS-authenticated service only when explicitly requested. Copy the displayed pairing code privately to the Android app's **Pair Mac** screen. Both devices must be on the same trusted network. Stop the bridge with Ctrl+C. Re-pair if the Mac address changes; revoke old credentials by running the bridge with `--rotate-key`. The public repository binds the service to its selected private IPv4 address rather than every interface.

Conversation memory uses local files, syncs across paired devices, and is bounded. Say **show shared history** on the Mac to view recent turns, or **clear shared history** to initiate a confirmed deletion. Clearing changes the journal generation so stale synced events cannot restore cleared data. The separate saved notes/settings are not erased. Stored journals are protected by filesystem/app permissions, not additional database encryption.

The phone has lightweight offline responses when disconnected. Full local AI normally runs on the Mac. This is not a standalone Android general-purpose neural model, remote control over the public internet, or an unrestricted computer-control interface.

## Diagnostics and uninstall

```bash
bash macos/Check.command
bash macos/Usage.command
bash macos/Control.command sleep
```

To remove the app without removing personal settings:
```bash
bash macos/Uninstall.command
```

To permanently remove AsterDesk-specific model weights, backups, journals and settings, stop the app and bridge first:
```bash
bash macos/Purge-Local-Data.command
```

The purge script requires explicit confirmation. It never removes shared tools, unrelated Ollama models or personal documents. Uninstall the Android companion separately when needed.

## Repository layout

```
Install.command        # native Mac installer entry point
macos/
  Sources/             # merged Swift/C source, including native self-tests
  Resources/           # original character artwork and animation sheets
  voice/               # optional isolated neural speech runtimes
android/               # native Java Android source, resources and APK build script
bridge/                # local TLS pairing, AI helper and memory synchronization
tests/                 # source validation and bridge integration test
docs/                  # design preview, architecture and release notes
.github/workflows/     # portable checks on pushes and pull requests
```

## Development and tests

Run portable checks with Python and Bash:
```bash
bash tests/run.sh
```

See [validation results](docs/VALIDATION.md), [privacy and limitations](docs/PRIVACY.md), and [licensing notes](docs/LICENSING.md). Native tests need Apple Silicon and a real macOS SDK. The repository does not provide a notarized binary, signed public APK, model weights, real device credentials or personal conversation data.

## License

AsterDesk's original source code and documentation are released under the [MIT License](LICENSE). The project's original artwork is offered under the same terms only to the extent that the project contributors own or control applicable rights. Third-party software, SDKs, services and model downloads are governed by their own terms. See [licensing notes](docs/LICENSING.md) and [publication guide](docs/PUBLISH.md).

## Complete downloadable source preview

[Download the original 5.4 source ZIP](https://github.com/shreyashzatale-pro/asterdesk-ai-companion/releases/download/v5.4.0-source-preview/AsterDesk-GitHub-5.4-Source.zip). Includes all assets and the optional CI configuration (not enabled in this repository).
