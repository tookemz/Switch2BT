import Foundation

/// Decoded fields from the common Switch 2 BLE input report (GATT 0x05).
/// BLE notifications omit the HID report-ID byte.
struct Switch2InputState {
    let reportCounter: UInt32
    let pressedButtons: Set<String>
    let leftStickX: Int
    let leftStickY: Int
    let rightStickX: Int
    let rightStickY: Int
    let leftStickNormalizedX: Double
    let leftStickNormalizedY: Double
    let rightStickNormalizedX: Double
    let rightStickNormalizedY: Double

    static func decode(_ data: Data) -> Switch2InputState? {
        // Common report 0x05 contains counter, buttons, and two packed sticks.
        guard data.count >= 16 else { return nil }

        func u8(_ offset: Int) -> UInt32 { UInt32(data[offset]) }
        func u32LE(_ offset: Int) -> UInt32 {
            u8(offset) | (u8(offset + 1) << 8) |
            (u8(offset + 2) << 16) | (u8(offset + 3) << 24)
        }
        func packedStick(_ offset: Int) -> (x: Int, y: Int) {
            let packed = u8(offset) | (u8(offset + 1) << 8) | (u8(offset + 2) << 16)
            return (Int(packed & 0x0FFF), Int((packed >> 12) & 0x0FFF))
        }
        func normalized(_ raw: Int) -> Double {
            max(-1.0, min(1.0, (Double(raw) - 2048.0) / 2047.0))
        }

        let counter = u32LE(0)
        let buttons = u32LE(4)
        let left = packedStick(10)
        let right = packedStick(13)

        let buttonMasks: [(String, UInt32)] = [
            ("Y", 0x00000001), ("X", 0x00000002),
            ("B", 0x00000004), ("A", 0x00000008),
            ("SR (R)", 0x00000010), ("SL (R)", 0x00000020),
            ("R", 0x00000040), ("ZR", 0x00000080),
            ("Minus", 0x00000100), ("Plus", 0x00000200),
            ("R Stick Click", 0x00000400), ("L Stick Click", 0x00000800),
            ("Home", 0x00001000), ("Capture", 0x00002000),
            ("C", 0x00004000), ("D-Pad Down", 0x00010000),
            ("D-Pad Up", 0x00020000), ("D-Pad Right", 0x00040000),
            ("D-Pad Left", 0x00080000), ("SR (L)", 0x00100000),
            ("SL (L)", 0x00200000), ("L", 0x00400000),
            ("ZL", 0x00800000), ("GR", 0x01000000),
            ("GL", 0x02000000)
        ]
        let pressed = Set(buttonMasks.compactMap { name, mask in
            (buttons & mask) != 0 ? name : nil
        })

        return Switch2InputState(
            reportCounter: counter,
            pressedButtons: pressed,
            leftStickX: left.x,
            leftStickY: left.y,
            rightStickX: right.x,
            rightStickY: right.y,
            leftStickNormalizedX: normalized(left.x),
            leftStickNormalizedY: normalized(left.y),
            rightStickNormalizedX: normalized(right.x),
            rightStickNormalizedY: normalized(right.y)
        )
    }
}
