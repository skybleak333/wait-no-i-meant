import MeantCore
import SwiftUI

extension TargetMode {
    var symbol: String {
        switch self {
        case .universal: "sparkles"
        case .claudeCode: "terminal"
        case .claudeGoal: "flag.checkered"
        case .chatGPT: "bubble.left.and.text.bubble.right"
        case .codex: "chevron.left.forwardslash.chevron.right"
        case .gemini: "diamond"
        case .cursor: "cursorarrow.rays"
        }
    }

    var tint: Color {
        switch self {
        case .universal: .indigo
        case .claudeCode, .claudeGoal: Color(red: 0.85, green: 0.45, blue: 0.29)
        case .chatGPT: Color(red: 0.06, green: 0.64, blue: 0.5)
        case .codex: .teal
        case .gemini: .blue
        case .cursor: .purple
        }
    }

    var summary: String {
        switch self {
        case .universal: "Чистая постановка без привязки к системе"
        case .claudeCode: "Результат первой строкой, до 800 знаков и 3 строк"
        case .claudeGoal: "Одна строка с /goal, не длиннее 4000 знаков"
        case .chatGPT: "Результат, затем контекст, вид ответа и ограничения"
        case .codex: "Цель, контекст, ограничения, «готово, когда»"
        case .gemini: "Ограничения в начале, задача в конце"
        case .cursor: "Коротко: что сделать, где и чего не трогать"
        }
    }
}

struct ModeBadge: View {
    let mode: TargetMode
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: mode.symbol)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(mode.tint)
            .frame(width: size, height: size)
            .background(mode.tint.opacity(0.16), in: .circle)
            .accessibilityLabel(mode.title)
    }
}

/// Клавиши сочетания в виде маленьких «клавиш».
struct KeyCaps: View {
    let parts: [String]
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .font(.system(size: compact ? 10 : 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, part.count > 1 ? 5 : 4)
                    .frame(minWidth: compact ? 16 : 18, minHeight: compact ? 16 : 18)
                    .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 4))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(parts.joined(separator: " "))
    }
}
