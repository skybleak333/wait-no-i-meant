import AppKit
import Carbon.HIToolbox

/// Сочетание клавиш: код клавиши и модификаторы.
struct Shortcut: Codable, Equatable, Hashable {
    var keyCode: UInt32
    var modifiers: UInt

    var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers).intersection(.deviceIndependentFlagsMask) }

    // Не пробел: ⌥Space открывает Gemini, ChatGPT и Raycast, ⌃Space и ⌃⌥Space переключают раскладку. macOS отдаёт
    // сочетание сразу всем, и окно другого приложения забирает фокус у панели.
    static let toggleDefault = Shortcut(keyCode: UInt32(kVK_ANSI_M), modifiers: NSEvent.ModifierFlags([.control, .option]).rawValue)
    static let selectionDefault = Shortcut(keyCode: UInt32(kVK_ANSI_M), modifiers: NSEvent.ModifierFlags([.control, .option, .shift]).rawValue)

    /// Приложение, которое по умолчанию занимает это сочетание, — для предупреждения в настройках.
    var knownConflict: String? {
        guard keyCode == UInt32(kVK_Space) else { return nil }
        return switch NSEvent.ModifierFlags(rawValue: modifiers).intersection([.command, .option, .control, .shift]) {
        case .option: "Это сочетание занимают Gemini, ChatGPT и Raycast"
        case [.option, .shift]: "Это сочетание может занимать Gemini"
        case .control, [.control, .option]: "Это сочетание переключает раскладку"
        case .command: "Это сочетание открывает Spotlight"
        default: nil
        }
    }
    static let escape = Shortcut(keyCode: UInt32(kVK_Escape), modifiers: 0)

    var carbonModifiers: UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }

    /// Символы модификаторов в порядке, принятом в macOS.
    var modifierSymbols: [String] {
        var symbols: [String] = []
        if flags.contains(.control) { symbols.append("⌃") }
        if flags.contains(.option) { symbols.append("⌥") }
        if flags.contains(.shift) { symbols.append("⇧") }
        if flags.contains(.command) { symbols.append("⌘") }
        return symbols
    }

    var keyName: String { Self.name(for: keyCode) }
    var display: String { (modifierSymbols + [keyName]).joined() }
    var parts: [String] { modifierSymbols + [keyName] }

    static func name(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "Esc"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        // Коды F-клавиш идут не по порядку (F1 = 122, F20 = 90), поэтому только словарь, без диапазона.
        case let code where functionKeys[code] != nil: return functionKeys[code]!
        default: return latinCharacter(for: keyCode)?.uppercased() ?? "#\(keyCode)"
        }
    }

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
        kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
        kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    /// Буква клавиши в латинской раскладке: у пользователя с русской раскладкой ⌥R, а не ⌥К.
    private static func latinCharacter(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return data.withUnsafeBytes { raw -> String? in
            guard let layout = raw.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            var deadKeys: UInt32 = 0
            var characters = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length, &characters)
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: characters, count: length)
        }
    }
}

/// Клавиша диктовки: коснуться — начать или закончить, держать — говорить, пока держишь.
enum PushToTalkKey: String, CaseIterable, Identifiable, Codable {
    case off, rightOption, rightCommand, function

    var id: String { rawValue }
    var title: String {
        switch self {
        case .off: "Выключено"
        case .rightOption: "Правый ⌥ Option"
        case .rightCommand: "Правый ⌘ Command"
        case .function: "🌐 Fn"
        }
    }

    /// Коротко, для подсказок: «Правый ⌥».
    var short: String {
        switch self {
        case .off: ""
        case .rightOption: "Правый ⌥"
        case .rightCommand: "Правый ⌘"
        case .function: "🌐 Fn"
        }
    }

    var keyCode: UInt16? {
        switch self {
        case .off: nil
        case .rightOption: UInt16(kVK_RightOption)
        case .rightCommand: UInt16(kVK_RightCommand)
        case .function: UInt16(kVK_Function)
        }
    }

    var flag: NSEvent.ModifierFlags {
        switch self {
        case .off: []
        case .rightOption: .option
        case .rightCommand: .command
        case .function: .function
        }
    }
}
