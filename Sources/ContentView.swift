import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var bluetooth: BluetoothManager

    var body: some View {
        NavigationStack {
            List {
                Section("Bluetooth status") {
                    Label(bluetooth.stateText,
                          systemImage: bluetooth.stateText == "Bluetooth On" ? "dot.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right")
                    HStack {
                        Button(bluetooth.isScanning ? "Stop scan" : "Scan nearby") {
                            bluetooth.isScanning ? bluetooth.stopScan() : bluetooth.startScan()
                        }
                        .buttonStyle(.borderedProminent)
                        if bluetooth.selectedName != nil {
                            Button("Disconnect", role: .destructive) { bluetooth.disconnect() }
                                .buttonStyle(.bordered)
                        }
                    }
                }

                Section("Nearby BLE devices (\(bluetooth.devices.count))") {
                    if bluetooth.devices.isEmpty {
                        Text("No devices found yet. Press Scan nearby.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(bluetooth.devices) { device in
                        Button {
                            bluetooth.connect(device)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(device.name).foregroundStyle(.primary)
                                    Text(device.id.uuidString)
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(device.rssi) dBm")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if let name = bluetooth.selectedName {
                    Section("Connected: \(name)") {
                        if bluetooth.discoveredServices.isEmpty {
                            Text("Discovering GATT services…")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(bluetooth.discoveredServices, id: \.self) { service in
                                Text(service).font(.caption.monospaced())
                            }
                        }
                    }
                }

                Section {
                    HStack {
                        Text("Activity log")
                        Spacer()
                        Button("Clear") { bluetooth.clearLog() }
                            .font(.caption)
                    }
                    ForEach(Array(bluetooth.log.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(.caption2, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("ControllerBridge")
        }
    }
}
