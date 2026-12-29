# Architecture

Mac: AppKit floating companion + illustrated sprite renderer / optional SceneKit procedural avatar. Swift controllers handle input, screen context, gestures, dialogs, and thermal quality. Apple speech or private local Python workers synthesize audio. Local models are accessed on localhost; online mode uses a separately consented HTTPS request.

Android: native Java companion with local journal, Android overlay, optional screen capture and system voice input/output. Portable image resources are bundled; signing keys are generated locally.

Continuity: authenticated Python TLS server on the chosen private LAN address, a certificate fingerprint and generated pairing token. The native Mac and phone journal share bounded events through an on-device folder. The bridge can invoke local Apple Foundation Models helper or locally installed Ollama. No public endpoint is required.

Source integration: base 4.8 + native compatibility repairs + continuity + 5.1 gesture/speech improvements + 5.2 native window actions + 5.3 expressive speech and presence + 5.4 bounded desktop agent. The final merged sources build directly; historical patchers and intermediate backups are not shipped.

Privacy is a behavior constraint: opt-in screen and desktop access for new installs, bounded controls, normal OS approval, no persistent screen recordings, and separate consent for online requests.
