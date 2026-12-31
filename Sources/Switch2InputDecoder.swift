import Foundation
import CoreBluetooth

/// Conservative decoder based only on the Joy-Con report layout already
/// present in this repository. Unknown report formats are left undecoded.
enum Switch2InputDecoder {
    private static let inputCharacteristic = CBUUID(string: "ab7de9be-89fe-49ad-828f-118f09df7fd2")

    static func decode(_ data: Data, kind: ControllerKind, characteristicUUID: CBUUID) -> Switch2DecodedInput? {
        guard characteristicUUID == inputCharacteristic, data.count >= 4 else { return nil }

        let bytes = [UInt8](data)
        let reportHeader = bytes[1]
        let buttonByte = bytes[2]
        let auxiliaryByte = bytes[3]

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

        case .proController2, .unknown:
            // Do not apply Joy-Con bit positions to the Pro Controller.
            // Its report format still needs a verified capture.
            return nil
        }

        let pressed = buttonMap.compactMap { mask, name in
            (buttonByte & mask) != 0 ? name : nil
        } + auxiliaryMap.compactMap { mask, name in
            (auxiliaryByte & mask) != 0 ? name : nil
        }

        return Switch2DecodedInput(
            pressedButtons: pressed,
            leftStick: "Not calibrated",
            rightStick: "Not calibrated"
        )
    }
}
