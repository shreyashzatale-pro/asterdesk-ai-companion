# Validation — consolidated 5.4 source repository

Executed on the available Linux development workspace:

- Successful complete assembly: base 4.8 → continuity → motion 5.1 → native window control 5.2 → expressive voice/presence 5.3 → desktop agent 5.4.
- Portable source tests passed: release version, key merged source markers, native compiler source list, original image file headers, Android manifest, per-file GitHub size limit, Bash syntax, Python parsing, and obvious-secret patterns.
- Mock test of the Kokoro ONNX speed-input type adapter passed. This is a targeted compatibility repair for the earlier int32/float mismatch; it is not verification against the actual model.
- Local Python HTTPS integration test passed: matching certificate fingerprint, invalid-token rejection, bidirectional memory-event retrieval, duplicate retry, offline sync, explicit history clearing and stale-generation rejection. The test uses a temporary directory and loopback interface, not a real phone.
- All historical source and build intermediates, previous APK, testing signing key, raw original reels, personal screenshots, model weights and personal files were excluded. A source-only archive is intended for GitHub.
- Fresh installs now default ambient screen capture and automated Mac actions off; the LAN bridge binds the selected private address, rather than all interfaces.

Not executed in this workspace: native Mac Swift/C compiler and linker, native self-tests, installed app UI, animated motion, accessibility, microphone/camera/screen capture, real MLX/Kokoro synthesis, physical-device power/thermal tests, rebuilt Android APK and installation. The original Android component previously passed a Java/resource/APK build, but the final public package is source-only with generalized greetings and has not been rebuilt in this workspace. A security audit, app notarization, and production readiness were not performed.

To reproduce portable checks: `bash tests/run.sh`. On an Apple Silicon Mac with suitable Command Line Tools: `bash Install.command --check-only`. See HISTORICAL-VALIDATION.md for earlier component-specific test reports.
