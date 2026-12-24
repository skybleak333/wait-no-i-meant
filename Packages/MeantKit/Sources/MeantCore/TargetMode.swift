import Foundation

/// Система, для которой готовится задача.
public enum TargetMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case universal
    case claudeCode
    case claudeGoal
    case chatGPT
    case codex
    case gemini
    case cursor

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .universal: String(localized: "Универсальный")
        case .claudeCode: "Claude Code"
        case .claudeGoal: "Claude /goal"
        case .chatGPT: "ChatGPT"
        case .codex: "Codex"
        case .gemini: "Gemini"
        case .cursor: "Cursor"
        }
    }

    /// Предел, после которого платформа откажется принимать текст.
    public var hardLimit: Int? {
        switch self {
        case .claudeGoal: 4_000
        default: nil
        }
    }

    /// Предел одной вставки: длиннее Claude Code сворачивает её в «[Pasted text]».
    /// Источник: code.claude.com/docs/en/terminal-config#paste-large-content
    public var foldLimit: (characters: Int, lines: Int)? {
        switch self {
        case .claudeCode, .claudeGoal: (800, 3)
        default: nil
        }
    }

    /// Команда, с которой должен начинаться текст.
    public var commandPrefix: String? {
        self == .claudeGoal ? "/goal " : nil
    }
}

public struct TextLength {
    /// Лимит `/goal` не описан точно, поэтому берём большее из числа символов и UTF-16:
    /// для эмодзи UTF-16 длиннее, и текст гарантированно проходит при любом способе подсчёта.
    public static func count(_ text: String) -> Int { max(text.count, text.utf16.count) }
}
