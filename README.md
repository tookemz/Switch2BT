# Switch 2 ControllerBridge — diagnostic starter

This is the first buildable milestone: an iOS Bluetooth LE discovery and GATT-inspection app. It is **not yet a Switch 2 protocol implementation and does not provide system-wide gamepad input**.

## Why this is only milestone 1

The Switch 2 controller uses a proprietary Bluetooth protocol. We first need a reliable capture of its advertised name, GATT services, characteristics, and connection behavior. A regular iOS app cannot register a virtual MFi controller for other apps. System-wide support needs a separate, device- and OS-specific system component, and Cyanide's RemoteCall tweak runner is not automatically a persistent driver/daemon host.

Do not install random kernel tweaks or run unverified offsets. Cyanide warns that experimental tweak runs can crash or restart the phone.

## Build from Windows

You can edit this repository on Windows, but Apple's iOS SDK and `xcodebuild` require macOS. The included GitHub Actions workflow builds on a hosted macOS runner.

1. Create a GitHub repository and upload these files.
2. Push to the `main` branch, or use Actions → Build iOS IPA → Run workflow.
3. Download the `ControllerBridge-unsigned-ipa` artifact.
4. Sign the IPA with your normal sideloading method before installing, unless your install method specifically supports unsigned apps.

No Apple signing certificate is included.

## Use

1. Install and open ControllerBridge.
2. Turn on the Switch 2 Pro Controller and put it into its Bluetooth pairing/discovery mode.
3. Tap **Scan nearby**.
4. Select the likely controller entry.
5. Save/share the activity log and provide the service/characteristic UUIDs for protocol work.

The app only connects and inspects GATT metadata. It does not send undocumented commands, change controller firmware, or claim to decode button reports yet.

## Next engineering milestone

Capture the controller's advertisement and GATT layout, then implement the documented/reverse-engineered handshake and report decoder. Only after that can we evaluate a safe, supported system integration path for the exact iPhone model and Cyanide build.
