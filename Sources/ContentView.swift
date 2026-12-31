import SwiftUI

struct ContentView: View {
    @StateObject private var bluetooth = BluetoothManager()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statusCard

                    HStack(spacing: 10) {
                        Button { bluetooth.startScan() } label: {
                            Label("Scan", systemImage: "dot.radiowaves.left.and.right")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button { bluetooth.stopScan() } label: {
                            Label("Stop", systemImage: "stop.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    if !bluetooth.controllers.isEmpty {
                        Text("Connected controllers")
                            .font(.title3.bold())
                        ForEach(bluetooth.controllers) { controller in
                            ControllerCard(controller: controller) {
                                bluetooth.disconnect(id: controller.id)
                            }
                        }
                    }

                    if !bluetooth.devices.isEmpty {
                        Text("Nearby devices")
                            .font(.title3.bold())
                        ForEach(bluetooth.devices) { device in
                            Button { bluetooth.connect(to: device) } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: icon(for: device.kind))
                                        .font(.title2)
                                        .frame(width: 34)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(device.name)
                                            .font(.headline)
                                            .foregroundColor(.primary)
                                        Text("\(device.kind.rawValue) · Signal \(device.rssi) dBm")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "link")
                                        .foregroundColor(.accentColor)
                                }
                                .padding(12)
                                .background(Color(.secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        Text("No devices found yet. Tap Scan, then put your controller into Bluetooth pairing mode.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Activity log").font(.title3.bold())
                        ForEach(Array(bluetooth.logs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(.caption2, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding()
            }
            .navigationTitle("Controller Bridge")
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Bluetooth status", systemImage: "antenna.radiowaves.left.and.right")
                .font(.headline)
            Text(bluetooth.status)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text("\(bluetooth.controllers.count) connected controller(s)")
                .font(.caption.weight(.semibold))
                .foregroundColor(.accentColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func icon(for kind: ControllerKind) -> String {
        switch kind {
        case .joyCon2Left, .joyCon2Right: return "gamecontroller"
        case .proController2: return "gamecontroller.fill"
        case .unknown: return "questionmark.circle"
        }
    }
}

private struct ControllerCard: View {
    let controller: ConnectedController
    let disconnect: () -> Void
    @State private var verifying = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: controller.kind == .proController2 ? "gamecontroller.fill" : "gamecontroller")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(controller.kind.rawValue).font(.headline)
                    Text(controller.name).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Label("Connected", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.green)
            }

            Divider()

            if controller.kind == .proController2 {
                ProController2View(controller: controller, verifying: $verifying)
            } else if controller.kind == .joyCon2Left || controller.kind == .joyCon2Right {
                JoyCon2View(controller: controller, verifying: $verifying)
            } else {
                InputReportView(controller: controller, verifying: $verifying)
            }

            HStack {
                Button {
                    verifying.toggle()
                } label: {
                    Label(verifying ? "Stop verification" : "Verify controller inputs",
                          systemImage: verifying ? "stop.circle" : "play.circle")
                }
                .buttonStyle(.borderedProminent)

                Spacer()

                Button("Disconnect", role: .destructive, action: disconnect)
                    .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

private struct JoyCon2View: View {
    let controller: ConnectedController
    @Binding var verifying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(controller.kind == .joyCon2Left ? "LEFT JOY-CON 2" : "RIGHT JOY-CON 2")
                .font(.caption.bold())
                .foregroundColor(.secondary)
            HStack(spacing: 5) {
                ForEach(buttonNames, id: \.self) { name in
                    ButtonIndicator(
                        title: name,
                        isPressed: isButtonPressed(name)
                    )
                }
            }
            InputReportView(controller: controller, verifying: $verifying)
        }
    }

    private var buttonNames: [String] {
        controller.kind == .joyCon2Left
            ? ["L", "ZL", "－", "◀", "▲", "▼", "▶", "SL", "SR"]
            : ["R", "ZR", "＋", "A", "B", "X", "Y", "SL", "SR"]
    }

    private func isButtonPressed(_ name: String) -> Bool {
        let pressed = controller.decodedInput?.pressedButtons ?? []
        switch name {
        case "◀": return pressed.contains("D-Pad Left")
        case "▶": return pressed.contains("D-Pad Right")
        case "▲": return pressed.contains("D-Pad Up")
        case "▼": return pressed.contains("D-Pad Down")
        case "SL": return pressed.contains(where: { $0.hasPrefix("SL") })
        case "SR": return pressed.contains(where: { $0.hasPrefix("SR") })
        default: return pressed.contains(name)
        }
    }
}

private struct ProController2View: View {
    let controller: ConnectedController
    @Binding var verifying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PRO CONTROLLER 2")
                .font(.caption.bold())
                .foregroundColor(.secondary)
            HStack(spacing: 5) {
                ForEach(["＋", "－", "HOME", "CAPTURE"], id: \.self) { name in
                    ButtonIndicator(title: name, isPressed: isButtonPressed(name))
                }
            }
            HStack(spacing: 5) {
                ForEach(["L", "ZL", "R", "ZR", "A", "B", "X", "Y"], id: \.self) { name in
                    ButtonIndicator(title: name, isPressed: isButtonPressed(name))
                }
            }
            HStack(spacing: 5) {
                ForEach(["D-Pad Up", "D-Pad Left", "D-Pad Down", "D-Pad Right"], id: \.self) { name in
                    ButtonIndicator(
                        title: ["D-Pad Up":"↑", "D-Pad Left":"←", "D-Pad Down":"↓", "D-Pad Right":"→"][name] ?? name,
                        isPressed: isButtonPressed(name)
                    )
                }
            }
            InputReportView(controller: controller, verifying: $verifying)
        }
    }

    private func isButtonPressed(_ name: String) -> Bool {
        let pressed = controller.decodedInput?.pressedButtons ?? []
        switch name {
        case "＋": return pressed.contains("＋")
        case "－": return pressed.contains("－")
        case "HOME": return pressed.contains("HOME")
        case "CAPTURE": return pressed.contains("CAPTURE")
        default: return pressed.contains(name)
        }
    }
}

private struct ButtonIndicator: View {
    let title: String
    let isPressed: Bool

    var body: some View {
        Text(title)
            .font(.caption2.bold())
            .foregroundColor(isPressed ? .white : .primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background {
                RoundedRectangle(cornerRadius: 7)
                    .fill(isPressed ? Color(red: 0.02, green: 0.30, blue: 0.92) : Color(.tertiarySystemBackground))
                    .shadow(color: isPressed ? Color.blue.opacity(0.95) : .clear, radius: isPressed ? 12 : 0)
                    .shadow(color: isPressed ? Color.cyan.opacity(0.65) : .clear, radius: isPressed ? 4 : 0)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(isPressed ? Color.cyan : Color.clear, lineWidth: 1.5)
            )
            .scaleEffect(isPressed ? 1.035 : 1.0)
            .animation(.easeOut(duration: 0.10), value: isPressed)
    }
}

private struct InputReportView: View {
    let controller: ConnectedController
    @Binding var verifying: Bool
    @State private var isFrozen = false
    @State private var frozenReport: String?
    @State private var frozenCount = 0

    private var displayedReport: String {
        if isFrozen {
            return frozenReport ?? "No report captured yet."
        }
        return controller.latestReport ?? "Waiting for controller report…"
    }

    private var displayedCount: Int {
        isFrozen ? frozenCount : controller.reportCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("Input report monitor").font(.subheadline.bold())
                Spacer()
                Text(verifying ? (isFrozen ? "Frozen" : "Live") : "Ready")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(verifying ? .green : .secondary)
            }
            Text("Reports received: \(verifying ? displayedCount : 0)")
                .font(.caption)
                .foregroundColor(.secondary)
            Text(verifying ? displayedReport : "Start verification to monitor incoming Bluetooth reports.")
                .font(.system(.caption2, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9)
                .background(Color(.tertiarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            HStack {
                Button(isFrozen ? "Resume live" : "Freeze report") {
                    if isFrozen {
                        isFrozen = false
                    } else {
                        frozenReport = controller.latestReport
                        frozenCount = controller.reportCount
                        isFrozen = true
                    }
                }
                .buttonStyle(.bordered)
                .disabled(!verifying || controller.latestReport == nil && !isFrozen)
                if isFrozen {
                    Text("Display paused; Bluetooth capture continues.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            if let decoded = controller.decodedInput {
                Text("Pressed: " + (decoded.pressedButtons.isEmpty ? "None" : decoded.pressedButtons.joined(separator: ", ")))
                    .font(.subheadline.bold())
                    .foregroundColor(decoded.pressedButtons.isEmpty ? .secondary : .green)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Left stick  •  " + decoded.leftStick)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
                Text("Right stick •  " + decoded.rightStick)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
            } else {
                Text("Waiting for a valid Switch 2 input report (at least 16 bytes).")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}
