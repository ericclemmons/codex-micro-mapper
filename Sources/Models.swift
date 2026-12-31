import CoreGraphics
import Foundation

struct ShortcutBinding: Codable, Equatable {
    var keyCode: UInt16
    var modifiers: UInt64

    static let hyperSpace = ShortcutBinding(
        keyCode: 49,
        modifiers: (1 << 17) | (1 << 18) | (1 << 19) | (1 << 20)
    )

    /// Hex listens for a bare held Option key.
    static let holdOption = ShortcutBinding(keyCode: 58, modifiers: 1 << 19)

    /// Releasing a bare modifier must also clear its flag, or it looks stuck down.
    /// 0x20 marks it as the left Option key.
    func flags(pressed: Bool) -> CGEventFlags {
        guard self == .holdOption else { return CGEventFlags(rawValue: modifiers) }
        return CGEventFlags(rawValue: pressed ? modifiers | 0x20 : 0)
    }

    private static let shift: UInt64 = 1 << 17
    private static let command: UInt64 = 1 << 20
    static let toggleBrowser = ShortcutBinding(keyCode: 38, modifiers: command | shift)
    static let toggleTerminal = ShortcutBinding(keyCode: 38, modifiers: command)
    static let settleThread = ShortcutBinding(keyCode: 1, modifiers: command | shift)
    static let newThread = ShortcutBinding(keyCode: 45, modifiers: command)
    static let back = ShortcutBinding(keyCode: 33, modifiers: command)
    static let forward = ShortcutBinding(keyCode: 30, modifiers: command)
    static let returnKey = ShortcutBinding(keyCode: 36, modifiers: 0)
    static let commandPalette = ShortcutBinding(keyCode: 40, modifiers: command)
    /// ⌘1 to ⌘4: the first four chats in T3 Code's sidebar.
    static let sidebarChats = (18...21).map { ShortcutBinding(keyCode: $0, modifiers: command) }

    var displayName: String {
        if self == .holdOption { return "HOLD ⌥" }
        let hyperMask: UInt64 = (1 << 17) | (1 << 18) | (1 << 19) | (1 << 20)
        if modifiers & hyperMask == hyperMask && modifiers & ~hyperMask == 0 {
            return "✦\(Self.keyName(for: keyCode))"
        }

        var parts: [String] = []
        if modifiers & (1 << 18) != 0 { parts.append("⌃") }
        if modifiers & (1 << 19) != 0 { parts.append("⌥") }
        if modifiers & (1 << 17) != 0 { parts.append("⇧") }
        if modifiers & (1 << 20) != 0 { parts.append("⌘") }
        parts.append(Self.keyName(for: keyCode))
        return parts.joined()
    }

    static func keyName(for keyCode: UInt16) -> String {
        let names: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z",
            7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W",
            14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2",
            20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9",
            26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O",
            32: "U", 33: "[", 34: "I", 35: "P", 36: "Return", 37: "L",
            38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",",
            44: "/", 45: "N", 46: "M", 47: ".", 48: "Tab", 49: "Space",
            50: "`", 51: "Delete", 53: "Escape", 65: ".", 67: "*",
            69: "+", 75: "/", 76: "Enter", 78: "-", 81: "=",
            82: "0", 83: "1", 84: "2", 85: "3", 86: "4", 87: "5",
            88: "6", 89: "7", 91: "8", 92: "9", 96: "F5", 97: "F6",
            98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11",
            109: "F10", 111: "F12", 115: "Home", 116: "Page Up",
            117: "Forward Delete", 119: "End", 121: "Page Down",
            123: "←", 124: "→", 125: "↓", 126: "↑",
        ]
        return names[keyCode] ?? "Key \(keyCode)"
    }
}

struct ButtonMapping: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var actionID: String?
    var shortcut: ShortcutBinding?
    /// Only type into T3 Code. If another app is in front, bring T3 Code forward instead.
    var t3Only: Bool?

    static let browser = ButtonMapping(
        id: UUID(uuidString: "26CCEEC1-2773-4473-B74C-9D425809B6FA")!,
        name: "Browser",
        actionID: "ACT06",
        shortcut: .toggleBrowser,
        t3Only: true
    )

    static let terminal = ButtonMapping(
        id: UUID(uuidString: "E8A5E00B-88A5-4420-B750-1DAC36B6B4F9")!,
        name: "Terminal",
        actionID: "ACT07",
        shortcut: .toggleTerminal,
        t3Only: true
    )

    static let settle = ButtonMapping(
        id: UUID(uuidString: "FC87C70F-3888-450E-9695-664D0EF065DB")!,
        name: "Settle",
        actionID: "ACT08",
        shortcut: .settleThread,
        t3Only: true
    )

    static let newThread = ButtonMapping(
        id: UUID(uuidString: "058127D1-1EAC-48E9-A1C8-1D7085C2BE2A")!,
        name: "New thread",
        actionID: "ACT09",
        shortcut: .newThread,
        t3Only: true
    )

    static let microphone = ButtonMapping(
        id: UUID(uuidString: "51CBBD83-D03B-4CCB-AFB4-03055C12041E")!,
        name: "Microphone",
        actionID: "ACT10",
        shortcut: .holdOption
    )

    /// Sends what you dictated. Without a shortcut this key jumps to the next waiting T3 Code thread.
    static let codex = ButtonMapping(
        id: UUID(uuidString: "9D096C90-A2E5-4CF5-BC23-8BF9FEC998AE")!,
        name: "Codex",
        actionID: "ACT12",
        shortcut: .returnKey
    )

    static let defaults = [browser, terminal, settle, newThread, microphone, codex]

    /// Up to v2 the Codex key had no shortcut out of the box. Everything else that was saved stays.
    static func fromV2(_ mappings: [ButtonMapping]) -> [ButtonMapping] {
        mappings.map { mapping in
            var mapping = mapping
            if mapping.id == codex.id, mapping.shortcut == nil { mapping.shortcut = .returnKey }
            return mapping
        }
    }

    static func addingMissingDefaults(to mappings: [ButtonMapping]) -> [ButtonMapping] {
        mappings + defaults.filter { defaultMapping in
            !mappings.contains { $0.id == defaultMapping.id }
        }
    }
}

struct HIDAction: Equatable {
    var id: String
    var pressed: Bool
}

enum HIDInput: Equatable {
    case key(HIDAction)
    /// `angle` runs clockwise from 0 = right (0.25 down, 0.5 left, 0.75 up).
    /// `distance` is 0 to 1, and returns to 0 on release.
    case stick(angle: Double, distance: Double)
}

/// Joins reports into CRLF-terminated JSON messages. Long ones span reports.
struct HIDDecoder {
    private var buffer: [UInt8] = []

    mutating func feed(_ report: [UInt8]) -> [HIDInput] {
        var bytes = report[...]
        if bytes.first == 0x06 { bytes = bytes.dropFirst() }
        if bytes.first == 0x02, bytes.count >= 2 {
            let length = Int(bytes[bytes.startIndex + 1])
            bytes = bytes.dropFirst(2).prefix(length)
        }
        buffer += bytes

        var inputs: [HIDInput] = []
        while let end = buffer.indices.dropLast().first(where: { buffer[$0] == 0x0d && buffer[$0 + 1] == 0x0a }) {
            if let input = HIDPayloadParser.parse(message: buffer[..<end]) { inputs.append(input) }
            buffer.removeSubrange(...(end + 1))
        }
        if buffer.count > 4096 { buffer.removeAll() }
        return inputs
    }
}

enum HIDPayloadParser {
    static func parse(message: ArraySlice<UInt8>) -> HIDInput? {
        guard let open = message.firstIndex(of: Character("{").asciiValue!),
              let object = try? JSONSerialization.jsonObject(with: Data(message[open...])) as? [String: Any],
              let payload = object["p"] as? [String: Any]
        else { return nil }

        switch object["m"] as? String {
        case "v.oai.rad":
            guard let angle = payload["a"] as? Double, let distance = payload["d"] as? Double else { return nil }
            return .stick(angle: angle, distance: distance)
        case "v.oai.hid":
            guard let key = payload["k"] as? String,
                  ["ACT", "AG", "ENC"].contains(where: key.hasPrefix),
                  let action = payload["act"] as? Int
            else { return nil }
            // Dial ticks have no release and arrive with arbitrary `act` values.
            let isTick = key == "ENC_CW" || key == "ENC_CC"
            return .key(HIDAction(id: key, pressed: isTick || action == 1))
        default:
            return nil
        }
    }

    /// Splits a message into 61-byte chunks. Bluetooth reports carry the report ID
    /// in the buffer and USB reports must not; the device silently drops the wrong one.
    static func frame(_ json: Data, bluetooth: Bool) -> [[UInt8]] {
        let bytes = [UInt8](json) + [0x0d, 0x0a]
        return stride(from: 0, to: bytes.count, by: 61).map { offset in
            let chunk = bytes[offset..<min(offset + 61, bytes.count)]
            let report = (bluetooth ? [0x06] : []) + [0x02, UInt8(chunk.count)] + chunk
            return report + Array(repeating: 0, count: (bluetooth ? 64 : 63) - report.count)
        }
    }
}

/// Turns stick positions into gestures. The first push picks an axis and keeps it
/// until release, so a sloppy scroll can't flick you out of the thread.
struct StickTracker {
    enum Event: Equatable {
        /// -1 (full speed up) to 1 (full speed down). 0 stops.
        case scroll(Double)
        case back, forward
    }

    private enum Gesture { case idle, scrolling, flicked }
    private var gesture = Gesture.idle

    mutating func update(angle: Double, distance: Double) -> Event? {
        let x = cos(angle * 2 * .pi) * distance
        let y = sin(angle * 2 * .pi) * distance
        if distance < 0.2 {
            defer { gesture = .idle }
            return gesture == .scrolling ? .scroll(0) : nil
        }
        switch gesture {
        case .scrolling:
            return .scroll(y)
        case .flicked:
            return nil
        case .idle:
            guard distance >= 0.5 else { return nil }
            if abs(y) >= abs(x) {
                gesture = .scrolling
                return .scroll(y)
            }
            gesture = .flicked
            return x > 0 ? .forward : .back
        }
    }
}
