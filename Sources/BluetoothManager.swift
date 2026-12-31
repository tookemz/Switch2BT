import Foundation
import CoreBluetooth

struct BLEDevice: Identifiable {
    let id: UUID
    let name: String
    let rssi: Int
    let peripheral: CBPeripheral
}

@MainActor
final class BluetoothManager: NSObject, ObservableObject {
    @Published var stateText = "Bluetooth not initialized"
    @Published var devices: [BLEDevice] = []
    @Published var selectedName: String?
    @Published var log: [String] = []
    @Published var discoveredServices: [String] = []
    @Published var isScanning = false

    private var central: CBCentralManager!
    private var connected: CBPeripheral?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        addLog("ControllerBridge ready. Turn on the controller and put it in pairing mode.")
    }

    func startScan() {
        guard central.state == .poweredOn else {
            addLog("Bluetooth is not ready: \(stateText)")
            return
        }
        devices.removeAll()
        discoveredServices.removeAll()
        isScanning = true
        addLog("Scanning for nearby Bluetooth LE devices…")
        central.scanForPeripherals(withServices: nil,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() {
        central.stopScan()
        isScanning = false
        addLog("Scan stopped.")
    }

    func connect(_ device: BLEDevice) {
        stopScan()
        selectedName = device.name
        connected = device.peripheral
        connected?.delegate = self
        addLog("Connecting to \(device.name)…")
        central.connect(device.peripheral, options: nil)
    }

    func disconnect() {
        if let connected { central.cancelPeripheralConnection(connected) }
    }

    func clearLog() {
        log.removeAll()
    }

    private func addLog(_ message: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        log.insert("[\(stamp)] \(message)", at: 0)
        if log.count > 150 { log.removeLast(log.count - 150) }
    }
}

extension BluetoothManager: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            switch central.state {
            case .poweredOn: stateText = "Bluetooth On"
            case .poweredOff: stateText = "Bluetooth Off"
            case .unauthorized: stateText = "Bluetooth permission denied"
            case .unsupported: stateText = "Bluetooth LE unsupported"
            case .resetting: stateText = "Bluetooth resetting"
            case .unknown: stateText = "Bluetooth state unknown"
            @unknown default: stateText = "Unknown Bluetooth state"
            }
            addLog(stateText)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String : Any],
                                    rssi RSSI: NSNumber) {
        let name = peripheral.name
            ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String
            ?? "Unnamed BLE device"
        let id = peripheral.identifier
        let rssi = RSSI.intValue
        Task { @MainActor in
            if let index = devices.firstIndex(where: { $0.id == id }) {
                devices[index] = BLEDevice(id: id, name: name, rssi: rssi, peripheral: peripheral)
            } else {
                devices.append(BLEDevice(id: id, name: name, rssi: rssi, peripheral: peripheral))
                devices.sort { $0.rssi > $1.rssi }
                addLog("Found \(name) (RSSI \(rssi) dBm)")
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            addLog("Connected to \(peripheral.name ?? "BLE device"). Discovering services…")
            peripheral.discoverServices(nil)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didFailToConnect peripheral: CBPeripheral,
                                    error: Error?) {
        Task { @MainActor in addLog("Connection failed: \(error?.localizedDescription ?? "unknown error")") }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDisconnectPeripheral peripheral: CBPeripheral,
                                    error: Error?) {
        Task { @MainActor in
            addLog("Disconnected.")
            selectedName = nil
            discoveredServices.removeAll()
            connected = nil
        }
    }
}

extension BluetoothManager: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didDiscoverServices error: Error?) {
        Task { @MainActor in
            if let error {
                addLog("Service discovery error: \(error.localizedDescription)")
                return
            }
            let services = peripheral.services ?? []
            discoveredServices = services.map { $0.uuid.uuidString }
            addLog("Discovered \(services.count) GATT service(s).")
            for service in services {
                addLog("Service: \(service.uuid.uuidString)")
                peripheral.discoverCharacteristics(nil, for: service)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didDiscoverCharacteristicsFor service: CBService,
                                error: Error?) {
        Task { @MainActor in
            if let error {
                addLog("Characteristic discovery error: \(error.localizedDescription)")
                return
            }
            for characteristic in service.characteristics ?? [] {
                let flags = [
                    characteristic.properties.contains(.read) ? "read" : nil,
                    characteristic.properties.contains(.write) ? "write" : nil,
                    characteristic.properties.contains(.notify) ? "notify" : nil,
                    characteristic.properties.contains(.indicate) ? "indicate" : nil
                ].compactMap { $0 }.joined(separator: ",")
                addLog("  Characteristic \(characteristic.uuid.uuidString) [\(flags)]")
            }
        }
    }
}
