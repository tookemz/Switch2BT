import Foundation
import CoreBluetooth
import Combine

struct BluetoothDevice: Identifiable {
    let id: UUID
    let name: String
    let rssi: Int
    let peripheral: CBPeripheral
}

final class BluetoothManager: NSObject, ObservableObject {
    @Published private(set) var status = "Starting Bluetooth…"
    @Published private(set) var devices: [BluetoothDevice] = []
    @Published private(set) var logs: [String] = []
    @Published private(set) var connectedName: String?

    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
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
        addLog("Scanning started. Put the controller in pairing mode.")
        central.scanForPeripherals(withServices: nil,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() {
        central.stopScan()
        if central.state == .poweredOn {
            status = "Scan stopped."
        }
        addLog("Scanning stopped.")
    }

    func connect(to device: BluetoothDevice) {
        stopScan()
        status = "Connecting to \(device.name)…"
        addLog("Connecting to \(device.name) (\(device.id.uuidString))")
        central.connect(device.peripheral, options: nil)
    }

    func disconnect() {
        guard let peripheral = peripherals.values.first(where: { $0.state == .connected }) else { return }
        central.cancelPeripheralConnection(peripheral)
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
        if logs.count > 80 { logs.removeLast(logs.count - 80) }
    }
}

extension BluetoothManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        status = bluetoothStateDescription
        addLog(status)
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
        connectedName = peripheral.name ?? "Bluetooth device"
        status = "Connected to \(connectedName ?? "device"). Discovering services…"
        addLog("Connected to \(connectedName ?? "device").")
        peripheral.delegate = self
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        status = "Connection failed."
        addLog("Connection failed: \(error?.localizedDescription ?? "Unknown error")")
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        connectedName = nil
        status = "Disconnected."
        addLog("Disconnected: \(error?.localizedDescription ?? "no error details")")
    }
}

extension BluetoothManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error = error {
            addLog("Service discovery error: \(error.localizedDescription)")
            return
        }
        let services = peripheral.services ?? []
        addLog("Discovered \(services.count) service(s).")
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
        let characteristics = service.characteristics ?? []
        addLog("\(service.uuid): \(characteristics.count) characteristic(s).")
        for characteristic in characteristics {
            addLog("  Characteristic: \(characteristic.uuid), properties: \(characteristic.properties)")
            if characteristic.properties.contains(.notify) {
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
        guard let data = characteristic.value else { return }
        let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        addLog("Data \(characteristic.uuid): \(hex)")
    }
}
