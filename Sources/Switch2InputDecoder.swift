import Foundation
import CoreBluetooth

/// Decodes the documented Switch 2 BLE input report layouts.
/// BLE GATT values omit the HID report-ID byte.
enum Switch2InputDecoder {
    private static let commonInputUUID = CBUUID(string: "ab7de9be-89fe-49ad-828f-118f09df7fd2")
    private static let leftNativeUUID = CBUUID(string: "cc1bbbb5-7354-4d32-a716-a81cb241a32a")
    private static let rightNativeUUID = CBUUID(string: "d5a9e01e-2ffc-4cca-b20c-8b67142bf442")

    static func decode(_ data: Data, kind: ControllerKind, characteristicUUID: CBUUID) -> Switch2DecodedInput? {
        let bytes = [UInt8](data)

        if characteristicUUID == leftNativeUUID, kind == .joyCon2Left {
            return decodeNativeSide(bytes, isLeft: true)
        }
        if characteristicUUID == rightNativeUUID, kind == .joyCon2Right {
            return decodeNativeSide(bytes, isLeft: false)
        }
        if characteristicUUID == commonInputUUID {
            return decodeCommon(bytes, kind: kind)
        }
        return nil
    }

    /// Native Joy-Con side report: button banks are GATT bytes 2 and 3.
    private static func decodeNativeSide(_ b: [UInt8], isLeft: Bool) -> Switch2DecodedInput? {
        guard b.count >= 8 else { return nil }
        let primary = b[2]
        let secondary = b[3]
        var pressed: [String] = []

        let primaryMap: [(UInt8, String)] = isLeft ? [
            (0x01, "D-Pad Down"), (0x02, "D-Pad Right"),
            (0x04, "D-Pad Left"), (0x08, "D-Pad Up"),
            (0x10, "L"), (0x20, "ZL"), (0x40, "－"), (0x80, "L3")
        ] : [
            (0x01, "B"), (0x02, "A"), (0x04, "Y"), (0x08, "X"),
            (0x10, "R"), (0x20, "ZR"), (0x40, "＋"), (0x80, "R3")
        ]
        let secondaryMap: [(UInt8, String)] = isLeft ? [
            (0x01, "CAPTURE"), (0x40, "SR (L)"), (0x80, "SL (L)")
        ] : [
            (0x01, "HOME"), (0x10, "C"), (0x40, "SR (R)"), (0x80, "SL (R)")
        ]

        pressed += primaryMap.compactMap { (primary & $0.0) != 0 ? $0.1 : nil }
        pressed += secondaryMap.compactMap { (secondary & $0.0) != 0 ? $0.1 : nil }

        let stick = packedStick(b[5], b[6], b[7])
        return Switch2DecodedInput(
            pressedButtons: pressed,
            leftStick: isLeft ? stick : "Not present on this Joy-Con",
            rightStick: isLeft ? "Not present on this Joy-Con" : stick
        )
    }

    /// Common report 0x05: four button bytes start at GATT offset 0x04.
    private static func decodeCommon(_ b: [UInt8], kind: ControllerKind) -> Switch2DecodedInput? {
        guard b.count >= 16 else { return nil }
        let button0 = b[4]
        let button1 = b[5]
        let button2 = b[6]
        let button3 = b[7]
        var pressed: [String] = []

        let map0: [(UInt8, String)] = [
            (0x01, "Y"), (0x02, "X"), (0x04, "B"), (0x08, "A"),
            (0x10, "SR (R)"), (0x20, "SL (R)"), (0x40, "R"), (0x80, "ZR")
        ]
        let map1: [(UInt8, String)] = [
            (0x01, "－"), (0x02, "＋"), (0x04, "R3"), (0x08, "L3"),
            (0x10, "HOME"), (0x20, "CAPTURE"), (0x40, "C")
        ]
        let map2: [(UInt8, String)] = [
            (0x01, "D-Pad Down"), (0x02, "D-Pad Up"),
            (0x04, "D-Pad Right"), (0x08, "D-Pad Left"),
            (0x10, "SR (L)"), (0x20, "SL (L)"), (0x40, "L"), (0x80, "ZL")
        ]
        let map3: [(UInt8, String)] = [(0x01, "GR"), (0x02, "GL")]

        pressed += map0.compactMap { (button0 & $0.0) != 0 ? $0.1 : nil }
        pressed += map1.compactMap { (button1 & $0.0) != 0 ? $0.1 : nil }
        pressed += map2.compactMap { (button2 & $0.0) != 0 ? $0.1 : nil }
        pressed += map3.compactMap { (button3 & $0.0) != 0 ? $0.1 : nil }

        let left = packedStick(b[10], b[11], b[12])
        let right = packedStick(b[13], b[14], b[15])
        return Switch2DecodedInput(pressedButtons: pressed, leftStick: left, rightStick: right)
    }

    private static func packedStick(_ b0: UInt8, _ b1: UInt8, _ b2: UInt8) -> String {
        let x = Int(b0) | (Int(b1 & 0x0f) << 8)
        let y = Int(b1 >> 4) | (Int(b2) << 4)
        return "X: \(x), Y: \(y) / 4095"
    }
}
