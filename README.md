# Switch 2 ControllerBridge

ControllerBridge is an iOS Bluetooth diagnostic app for investigating Nintendo Switch 2 controllers.

## Current development branch

The `feature/controller-input-testing` branch adds:

- Separate Joy-Con 2 and Pro Controller 2 interface layouts when the advertised device name can be identified.
- A collection of connected peripherals instead of one global connected-controller slot.
- Independent disconnect actions for each connected peripheral.
- Continued scanning while connecting, so another controller can be discovered.
- CoreBluetooth state restoration callbacks and a restoration identifier.
- Per-controller notification-report counters and a raw hexadecimal report monitor.
- An input-verification toggle in each controller card.

## Important protocol limitations

This is still a Bluetooth/GATT diagnostic milestone, not a completed Switch 2 input driver.

The button and stick graphics are layout guides. The app currently records incoming characteristic values as hexadecimal data; it does **not** decode them into verified button states, joystick coordinates, trigger values, or motion data. The Joy-Con 2 / Pro Controller 2 identification currently uses advertised device-name heuristics and must be confirmed against real controller advertisements.

Do not treat a controller as supported merely because CoreBluetooth reports a connection. The actual controller transport, service layout, authentication/handshake, report format, and notification behavior must be established from captures before implementing a decoder. The current generic GATT discovery does not establish that every controller model exposes its input reports through CoreBluetooth.

## Multiple controllers

The Bluetooth manager now stores peripherals by UUID and maintains independent connection/report state. It no longer disconnects the first connected peripheral as a side effect of connecting another one. Whether two specific Switch 2 controllers can remain connected simultaneously still needs to be verified on the target iPhone and iOS version.

## Background and restoration behavior

The manager uses CoreBluetooth state preservation/restoration and implements `centralManager(_:willRestoreState:)`. This is not a guarantee of an uninterrupted connection. iOS controls background execution, may suspend or terminate an app, and does not promise restoration after a user force-quits it. A background-capable app configuration and device testing are required; restoration cannot turn an unsupported Bluetooth transport into a supported one.

## Input tester

Each detected controller card has its own **Verify controller inputs** toggle and raw report monitor. While verification is enabled, the UI shows incoming report count and the latest raw report. This is intentionally not presented as decoded input until the report format has been validated.

## Build

Apple's iOS SDK and `xcodebuild` require macOS. The repository's GitHub Actions workflow can build on a hosted macOS runner. Follow the workflow instructions and sign the resulting app using your normal development/sideloading process.

## Next protocol milestone

For each controller model, capture:

1. The exact advertised local name and manufacturer/service data.
2. The transport and GATT services/characteristics exposed by the OS.
3. Which characteristic notifications actually change while buttons and sticks are used.
4. Repeated report samples for known individual inputs and neutral state.

Use those captures to establish a verified report layout before adding button/axis decoding. Keep Joy-Con 2 and Pro Controller 2 protocol handlers separate unless captures demonstrate that they share a format.
