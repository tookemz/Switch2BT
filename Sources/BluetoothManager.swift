import Foundation
import CoreBluetooth
import Combine

enum ControllerKind: String {
    case joyCon2Left = "Joy-Con 2 (Left)"
    case joyCon2Right = "Joy-Con 2 (Right)"
    case proController2 = "Pro Controller 2"
    case unknown = "Nintendo controller"

    static func identify(_ name: String) -> ControllerKind {
        let value = name.lowercased()
        if value.contains("pro") && value.contains("controller") && (value.contains("2") || value.contains("switch")) {
            return .proController2
        }
        if value.contains("joy") && (value.contains("2") || value.contains("switch")) {
            if value.contains("(l)") || value.contains("left") { return .joyCon2Left }
            if value.contains("(r)") || value.contains("right") { return .joyCon2Right }
            return .joyCon2Left
        }
        return .unknown
    }
}

struct BluetoothDevice: Identifiable {
    let id: UUID
    let name: String
    let rssi: Int
    let peripheral: CBPeripheral

    var kind: ControllerKind { ControllerKind.identify(name) }
}

struct Switch2DecodedInput {
    let pressedButtons: [String]
    let leftStick: String
    let rightStick: String
}

struct ConnectedController: Identifiable {
    let id: UUID
    let name: String
    let kind: ControllerKind
    let latestReport: String?
    let reportCount: Int
    let decodedInput: Switch2DecodedInput?
    let isConnected: Bool
}

final class BluetoothManager: NSObject, ObservableObject {
    @Published private(set) var status = "Starting Bluetooth…"
    @Published private(set) var devices: [BluetoothDevice] = []
    @Published private(set) var controllers: [ConnectedController] = []
    @Published private(set) var logs: [String] = []
    @Published private(set) var isScanning = false

    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var latestReports: [UUID: String] = [:]
    private var reportCounts: [UUID: Int] = [:]
    private var decodedInputs: [UUID: Switch2DecodedInput] = [:]
    private var lastLoggedButtonStates: [UUID: String] = [:]
    private var lastReportLogTimes: [String: Date] = [:]
    private var connectedIDs = Set<UUID>()

    override init() {
        super.init()
        central = CBCentralManager(
            delegate: self,
            queue: .main
        )
        addLog("Controller Bridge ready.")
    }

    func startScan() {
        guard central.state == .poweredOn else {
            status = bluetoothStateDescription
            addLog("Cannot scan: \(status)")
            return
        }
        devices.removeAll()
        status = "Scanning for Bluetooth devices…"
        isScanning = true
        addLog("Scanning started. Put each controller in pairing mode.")
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
    }

    func stopScan() {
        central.stopScan()
        isScanning = false
        if central.state == .poweredOn { status = "Scan stopped." }
        addLog("Scanning stopped.")
    }

    func connect(to device: BluetoothDevice) {
        guard central.state == .poweredOn else {
            status = bluetoothStateDescription
            return
        }
        peripherals[device.id] = device.peripheral
        guard device.peripheral.state != .connected,
              device.peripheral.state != .connecting else { return }
        status = "Connecting to \(device.name)…"
        addLog("Connecting to \(device.name) (\(device.id.uuidString)).")
        // Keep scanning so a second Joy-Con can be discovered and connected.
        central.connect(device.peripheral, options: nil)
    }

    func disconnect(id: UUID) {
        guard let peripheral = peripherals[id] else { return }
        central.cancelPeripheralConnection(peripheral)
    }

    func disconnectAll() {
        for id in connectedIDs {
            if let peripheral = peripherals[id] {
                central.cancelPeripheralConnection(peripheral)
            }
        }
    }

    func controllerName(for id: UUID) -> String {
        peripherals[id]?.name ?? "Controller"
    }

    private var bluetoothStateDescription: String {
        switch central.state {
        case .unknown: return "Bluetooth state is unknown."
        case .resetting: return "Bluetooth is resetting."
        case .unsupported: return "Bluetooth LE is not supported on this device."
        case .unauthorized: return "Bluetooth permission is not authorized. Check Settings."
        case .poweredOff: return "Bluetooth is turned off. Turn it on in Settings."
        case .poweredOn: return "Bluetooth is ready."
        @unknown default: return "Bluetooth state unavailable."
        }
    }

    private func addLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        logs.insert("[\(formatter.string(from: Date()))] \(message)", at: 0)
        if logs.count > 100 { logs.removeLast(logs.count - 100) }
    }

    private func refreshControllers() {
        controllers = connectedIDs.compactMap { id in
            guard let peripheral = peripherals[id] else { return nil }
            let name = peripheral.name ?? "Bluetooth controller"
            return ConnectedController(
                id: id,
                name: name,
                kind: ControllerKind.identify(name),
                latestReport: latestReports[id],
                reportCount: reportCounts[id, default: 0],
                decodedInput: decodedInputs[id],
                isConnected: peripheral.state == .connected
            )
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func decodeInputReport(_ data: Data, kind: ControllerKind) -> Switch2DecodedInput? {
        // Captured Joy-Con 2 BLE reports use controller-specific headers,
        // with button flags in bytes 2 and 3 (zero-based).
        guard data.count >= 4 else { return nil }

        let reportHeader = data[1]
        let buttonByte = data[2]
        let auxiliaryByte = data[3]

        let buttonMap: [(UInt8, String)]
        let auxiliaryMap: [(UInt8, String)]

        switch kind {
        case .joyCon2Left:
            guard reportHeader == 0x1C else { return nil }
            buttonMap = [
                (0x01, "D-Pad Down"), (0x02, "D-Pad Right"),
                (0x04, "D-Pad Left"), (0x08, "D-Pad Up"),
                (0x10, "L"), (0x20, "ZL"),
                (0x40, "－"), (0x80, "L3")
            ]
            auxiliaryMap = [
                (0x01, "CAPTURE"), (0x40, "SR (L)"), (0x80, "SL (L)")
            ]

        case .joyCon2Right:
            guard reportHeader == 0x18 else { return nil }
            buttonMap = [
                (0x01, "B"), (0x02, "A"),
                (0x04, "Y"), (0x08, "X"),
                (0x10, "R"), (0x20, "ZR"), (0x40, "＋")
            ]
            auxiliaryMap = [
                (0x01, "HOME"), (0x40, "SR (R)"), (0x80, "SL (R)")
            ]

        default:
            // Pro Controller 2 and unknown devices are not mapped yet.
            return nil
        }

        let pressed = buttonMap.compactMap { mask, name in
            (buttonByte & mask) != 0 ? name : nil
        } + auxiliaryMap.compactMap { mask, name in
            (auxiliaryByte & mask) != 0 ? name : nil
        }

        // Stick-axis offsets and calibration still need separate validation.
        return Switch2DecodedInput(
            pressedButtons: pressed,
            leftStick: "Not calibrated",
            rightStick: "Not calibrated"
        )
    }

    private func inspect(_ peripheral: CBPeripheral) {
        peripheral.delegate = self
        peripheral.discoverServices(nil)
    }
}

extension BluetoothManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        status = bluetoothStateDescription
        if central.state != .poweredOn { isScanning = false }
        addLog(status)
    }

    func centralManager(_ central: CBCentralManager,
                        willRestoreState dict: [String: Any]) {
        let restored = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral] ?? []
        addLog("CoreBluetooth restored \(restored.count) peripheral(s).")
        for peripheral in restored {
            peripherals[peripheral.identifier] = peripheral
            if peripheral.state == .connected {
                connectedIDs.insert(peripheral.identifier)
                inspect(peripheral)
            }
        }
        refreshControllers()
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        let name = peripheral.name
            ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String
            ?? "Unnamed Bluetooth device"

        peripherals[peripheral.identifier] = peripheral
        let item = BluetoothDevice(id: peripheral.identifier, name: name,
                                   rssi: RSSI.intValue, peripheral: peripheral)

        if let index = devices.firstIndex(where: { $0.id == item.id }) {
            devices[index] = item
        } else {
            devices.append(item)
            devices.sort { $0.rssi > $1.rssi }
            addLog("Found: \(name), RSSI \(RSSI)")
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectedIDs.insert(peripheral.identifier)
        status = "Connected to \(peripheral.name ?? "controller"). Discovering services…"
        addLog("Connected: \(peripheral.name ?? peripheral.identifier.uuidString).")
        inspect(peripheral)
        refreshControllers()
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        status = "Connection failed."
        addLog("Connection failed for \(peripheral.name ?? "controller"): \(error?.localizedDescription ?? "Unknown error")")
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        connectedIDs.remove(peripheral.identifier)
        latestReports.removeValue(forKey: peripheral.identifier)
        reportCounts.removeValue(forKey: peripheral.identifier)
        decodedInputs.removeValue(forKey: peripheral.identifier)
        lastLoggedButtonStates.removeValue(forKey: peripheral.identifier)
        status = "Disconnected: \(peripheral.name ?? "controller")."
        addLog(status)
        refreshControllers()
    }
}

extension BluetoothManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error = error {
            addLog("Service discovery error: \(error.localizedDescription)")
            return
        }
        let services = peripheral.services ?? []
        addLog("\(peripheral.name ?? "Controller"): discovered \(services.count) service(s).")
        for service in services {
            addLog("Service: \(service.uuid)")
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        if let error = error {
            addLog("Characteristic discovery error: \(error.localizedDescription)")
            return
        }
        for characteristic in service.characteristics ?? [] {
            addLog("\(service.uuid) characteristic: \(characteristic.uuid), properties: \(characteristic.properties)")
            if characteristic.properties.contains(.notify) || characteristic.properties.contains(.indicate) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
            if characteristic.properties.contains(.read) {
                peripheral.readValue(for: characteristic)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        if let error = error {
            addLog("Read/notify error for \(characteristic.uuid): \(error.localizedDescription)")
            return
        }
        guard let data = characteristic.value, !data.isEmpty else { return }
        let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        latestReports[peripheral.identifier] = hex
        reportCounts[peripheral.identifier, default: 0] += 1

        if characteristic.uuid == CBUUID(string: "ab7de9be-89fe-49ad-828f-118f09df7fd2"),
           let decoded = decodeInputReport(data, kind: ControllerKind.identify(peripheral.name ?? "Nintendo controller")) {
            decodedInputs[peripheral.identifier] = decoded
            let state = decoded.pressedButtons.isEmpty ? "None" : decoded.pressedButtons.joined(separator: ", ")
            if lastLoggedButtonStates[peripheral.identifier] != state {
                lastLoggedButtonStates[peripheral.identifier] = state
                addLog("\(peripheral.name ?? "Controller") buttons: \(state)")
            }
        }
        refreshControllers()

        // Raw input notifications can arrive many times per second. Keep the
        // live monitor updated, but throttle Activity Log entries so they remain readable.
        let logKey = "\(peripheral.identifier.uuidString)-\(characteristic.uuid.uuidString)"
        let now = Date()
        if let previousLogTime = lastReportLogTimes[logKey],
           now.timeIntervalSince(previousLogTime) < 1.5 {
            return
        }
        lastReportLogTimes[logKey] = now
        addLog("Report from \(peripheral.name ?? "controller") [\(characteristic.uuid)]: \(hex)")
    }
}
