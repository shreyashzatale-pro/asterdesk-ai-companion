# Privacy, behavior and release limitations

## Controls
- Fresh installs default to automatic screen awareness, macOS actions and autonomous desktop actions **off**. The user can enable them through the companion menu. Existing explicit preference values are retained.
- No Full Disk Access is required for normal operation. Screen/camera/microphone/Accessibility permissions use ordinary operating-system approvals. Camera detection is a cue, not a reliable measurement of your feelings.
- The optional desktop agent uses bounded and pre-defined app/window behavior. No arbitrary model-generated shell execution, credential entry, purchases or unrestricted device automation. Sensitive supported operations request confirmation.
- Sleep/hide and thermal policies reduce ongoing processing; do not infer zero battery or CPU usage. Monitor the app via Activity Monitor.

## Data
- The shared local journal can contain private conversations. It is stored under the application's support directory. Delete or inspect history using the documented commands. Keep FileVault and device screen lock enabled if appropriate.
- The paired bridge is intended for trusted local networks, not port forwarding or public exposure. TLS pins and randomly generated credentials are used for authentication. The pairing code grants access to the local journal; do not share it. History is not additionally encrypted at rest.
- Android speech recognition depends on the system service; an offline preference may not guarantee offline recognition. Only enable Android or Mac screen capture when wanted.
- Online OpenAI mode requires separate explicit approval and credentials; API keys go to Keychain, not source files. AI services and local inference can be wrong.
- No user secrets are bundled. Actual native permission, security, speech and network behavior have not been certified or audited for production; use the app as a prototype.

## Creative and technical limits
- 2D character artwork is original project artwork; motion remains pose/sprite-based. The optional procedural 3D model is stylized and not the same as the detailed illustration.
- Simulated mood, voice and lip animation do not represent real feelings, consciousness or bodily sensation. No real-person voice cloning is included.
- The offline voice setup downloads model weights and packages; disk usage, battery use, latency and quality vary. There is no promise of 100% accuracy or universal language coverage.
- Mac/Android shared memory uses bounded journals and requires ongoing device availability for advanced phone-mode AI.
- The 5.4 version retains existing bundle/package identifiers for compatibility. Names of characters are fictional; personalized greetings from the earlier build have been generalized.
