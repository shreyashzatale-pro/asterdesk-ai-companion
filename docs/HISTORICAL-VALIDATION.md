# Historical component validation
These reports describe earlier component tests; they do not prove that the merged public release builds or runs on actual devices.

~~~text
AsterDesk Companion 4.8 — package checks (Linux host, not native Mac)
PASS: all 8 command scripts parse with bash and are executable.
PASS: version 4.8 / build 480 property list parse.
PASS: all 25 PNGs decoded; original illustration bytes unchanged.
PASS: static wiring for automatic local engine selection, local-owned process stop, one-time provisioning, task context, adaptive speech locale, word-based mouth interpolation, hair/cloth geometry and simplified interface.
PASS: all Swift sources included in installer; the native self-test runs before old version replacement.
PASS: scoped system, online consent, screen safety, and power modules retained.
NOT RUN: Swift compiler, SceneKit renderer/visual inspection, real mesh collision simulation, local model availability/provisioning, speech/lip accuracy, permissions, native UI, battery and thermal performance. Native self-test uses fixtures and geometry structure checks; actual operation requires real Mac.
~~~

~~~text
AsterDesk 5.3 validation
- Patch applications succeeded on prior 5.2 basic, automatic-screen and continuity source variants; reapplication returned already applied.
- Complete original 4.8 -> 5.1 -> 5.2 -> 5.3 source patch chain succeeded.
- Shell syntax checked with bash -n; Python sources byte-compiled.
- Added 15 deterministic native presence checks, to be executed by original installer before replacing the installed app.
- Input-state and screen-warning gating verified by source inspection. Does not prove native UI, graphics or speech function.
- Expressive voice uses published MLX Qwen3-TTS preset-voice API. Real model synthesis is tested during Mac setup; actual offline generation, listening quality and performance remain unverified in Linux.
- Mocked voice backend produced a valid PCM WAV and received expected preset/style parameters; this was NOT real TTS inference.
~~~

~~~text
AsterDesk Desktop Agent 5.4 validation
- Source patch successfully applied and re-applied to four 5.3 source variants
  (including original 4.8-to-5.3 upgrade, basic, auto and continuity).
- Python patcher byte-compiles and shell installer passes bash -n.
- Checked original speech function bytes are unchanged.
- Study cue regex positive/negative fixtures passed; this tests regex syntax
  and matching, not real macOS OCR.
- Added 21 deterministic native checks for bounded choices, security-sensitive
  cue rejection, layout geometry, multi-display recovery, previews, deadlines,
  input activity and app-switch cancellation. Native installer runs these
  before replacing the installed app; they were not executed on Linux.
- Native Swift compilation, Mac Accessibility permission, launching Calculator,
  actual window moves, speech and rendered animations are not tested here.
~~~

~~~text
AsterDesk Mobile + Continuity 1.0
Verified in build workspace:
- Android Java compilation (SDK 35, min API 26): passed with non-blocking deprecated API/unused field warnings.
- Android resource packaging, D8 conversion, APK zipalignment, v2/v3 app signature verification: passed.
- APK ZIP integrity and package metadata: passed.
- Python local HTTPS test: pinned certificate fingerprint, token authentication, phone-to-Mac journal write, Mac-to-phone event retrieval, disconnected phone event sync, duplicate-ID retry, explicitly confirmed journal clear, stale generation rejection: passed.
- Mac source patch applied to base and previously patched source: static checks passed.
- Mac shell installer syntax and Python syntax: passed.

Not verified in this Linux build workspace:
- Native macOS recompile after continuity patch, Apple FoundationModels CLI execution, real Ollama model responses.
- Android installation and physical phone overlay, TTS, microphone, screen projection, real network pairing and battery.
- Long-term performance or production security certification.
~~~

