import Foundation

/// Собирает текст под платформу из `TaskDraft`.
///
/// Меняет только порядок и подачу. Пустые разделы не выводит, от себя ничего не добавляет.
/// Обоснование формата каждой платформы — `docs/research/03-prompting-guides.md`.
public enum TaskRenderer {
    public static func render(_ draft: TaskDraft, for mode: TargetMode, language: String?) -> String {
        let labels = SectionLabels.forLanguage(language)
        let text = switch mode {
        case .universal: universal(draft, labels)
        case .claudeCode: claudeCode(draft, labels)
        case .claudeGoal: claudeGoal(draft, labels)
        case .chatGPT: chatGPT(draft, labels)
        case .codex: codex(draft, labels)
        case .gemini: gemini(draft, labels)
        case .cursor: cursor(draft, labels)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Платформы

    private static func universal(_ draft: TaskDraft, _ labels: SectionLabels) -> String {
        if let short = shortForm(draft, labels) { return short }
        return blocks([
            sentence(draft.task),
            section(labels.context, draft.context),
            section(labels.details, draft.details),
            section(labels.limits, draft.limits),
            section(labels.output, draft.output),
            section(labels.done, draft.done),
            section(labels.alsoSaid, draft.verbatim),
        ])
    }

    /// Claude Code: результат первой строкой, затем контекст, затем ограничения.
    /// Три строки и 800 символов — чтобы терминал не свернул вставку; если не влезает, обычные списки.
    private static func claudeCode(_ draft: TaskDraft, _ labels: SectionLabels) -> String {
        let hasSteps = draft.allItems.contains { $0.order != nil }
        if !hasSteps, draft.verbatim.isEmpty {
            let compact = lines([
                sentence(draft.task),
                (draft.context + draft.details + draft.output).map { sentence($0.text) }.joined(separator: " "),
                [inline(labels.limits, draft.limits), inline(labels.done, draft.done)]
                    .compactMap(\.self).joined(separator: " "),
            ])
            if fits(compact, TargetMode.claudeCode.foldLimit) { return compact }
        }
        return universal(draft, labels)
    }

    /// `/goal`: одна строка — конечное состояние, детали, ограничения и условие готовности предложениями.
    private static func claudeGoal(_ draft: TaskDraft, _ labels: SectionLabels) -> String {
        var parts = [sentence(draft.task)]
        parts += (draft.context + draft.details + draft.output).map { item in
            item.order.map { "\($0)) " + sentence(item.text) } ?? sentence(item.text)
        }
        parts.append(contentsOf: [inline(labels.limits, draft.limits), inline(labels.done, draft.done)].compactMap(\.self))
        if !draft.verbatim.isEmpty {
            parts.append(labels.alsoSaid + ": " + draft.verbatim.map { clause($0.text) }.joined(separator: "; ") + ".")
        }
        let condition = parts.filter { !$0.isEmpty && $0 != "." }.joined(separator: " ").replacing("\n", with: " ")
        return condition.isEmpty ? "" : "/goal " + condition
    }

    private static func chatGPT(_ draft: TaskDraft, _ labels: SectionLabels) -> String {
        if let short = shortForm(draft, labels) { return short }
        return blocks([
            sentence(draft.task),
            section("**\(labels.context)**", draft.context, colon: false),
            section("**\(labels.details)**", draft.details, colon: false),
            section("**\(labels.output)**", draft.output, colon: false),
            section("**\(labels.limits)**", draft.limits, colon: false),
            section("**\(labels.done)**", draft.done, colon: false),
            section("**\(labels.alsoSaid)**", draft.verbatim, colon: false),
        ])
    }

    /// Codex: официальная схема Goal / Context / Constraints / Done when.
    private static func codex(_ draft: TaskDraft, _ labels: SectionLabels) -> String {
        if draft.allItems.isEmpty { return sentence(draft.task) }
        let goal = ([labels.goal + ": " + sentence(draft.task)] + bullets(draft.details + draft.output)).joined(separator: "\n")
        return blocks([
            goal,
            section(labels.context, draft.context),
            section(labels.limits, draft.limits),
            section(labels.done, draft.done),
            section(labels.alsoSaid, draft.verbatim),
        ])
    }

    /// Gemini: ограничения и формат в начале, задача в конце, один вид разметки.
    private static func gemini(_ draft: TaskDraft, _ labels: SectionLabels) -> String {
        if let short = shortForm(draft, labels) { return short }
        let constraints = draft.limits + draft.output
        if constraints.isEmpty, draft.context.isEmpty { return universal(draft, labels) }
        return blocks([
            section("# " + labels.limitsAndOutput, constraints, colon: false),
            section("# " + labels.context, draft.context, colon: false),
            (["# " + labels.task, sentence(draft.task)] + bullets(draft.details)).joined(separator: "\n"),
            section("# " + labels.done, draft.done, colon: false),
            section("# " + labels.alsoSaid, draft.verbatim, colon: false),
        ])
    }

    /// Cursor: короткий связный текст — что сделать, где, чего не трогать.
    private static func cursor(_ draft: TaskDraft, _ labels: SectionLabels) -> String {
        let hasSteps = draft.allItems.contains { $0.order != nil }
        let lead = [sentence(draft.task)] + draft.context.map { sentence($0.text) }
        let body = draft.details + draft.output
        let compact = body.count <= 2 && !hasSteps
        return lines([
            (lead + (compact ? body.map { sentence($0.text) } : [])).joined(separator: " "),
            compact ? nil : bullets(body).joined(separator: "\n"),
            inline(labels.limits, draft.limits),
            inline(labels.done, draft.done),
            section(labels.alsoSaid, draft.verbatim),
        ])
    }

    // MARK: - Кирпичики

    /// Одна-две мысли не требуют заголовков.
    private static func shortForm(_ draft: TaskDraft, _ labels: SectionLabels) -> String? {
        let items = draft.allItems
        guard items.count <= 2, draft.verbatim.isEmpty, !items.contains(where: { $0.order != nil }) else { return nil }
        let text = ([sentence(draft.task)] + (draft.context + draft.details + draft.output + draft.limits).map { sentence($0.text) }
            + [inline(labels.done, draft.done)].compactMap(\.self)).joined(separator: " ")
        return text.count <= 400 ? text : nil
    }

    private static func section(_ title: String, _ items: [TaskDraft.Item], colon: Bool = true) -> String? {
        guard !items.isEmpty else { return nil }
        return ([title + (colon ? ":" : "")] + bullets(items)).joined(separator: "\n")
    }

    private static func bullets(_ items: [TaskDraft.Item]) -> [String] {
        items.map { item in (item.order.map { "\($0). " } ?? "- ") + item.text }
    }

    private static func inline(_ title: String, _ items: [TaskDraft.Item]) -> String? {
        guard !items.isEmpty else { return nil }
        return title + ": " + items.enumerated().map { index, item in
            index == 0 ? lowercasedFunctionWord(clause(item.text)) : clause(item.text)
        }.joined(separator: "; ") + "."
    }

    /// После двоеточия «Не трогай» → «не трогай». Только служебные слова: «Олег» и «Laravel» остаются с заглавной.
    static func lowercasedFunctionWord(_ text: String) -> String {
        let first = text.prefix { $0.isLetter || $0 == "'" || $0 == "’" }
        guard functionWords.contains(first.lowercased()), first.first?.isUppercase == true else { return text }
        return text.prefix(1).lowercased() + text.dropFirst()
    }

    private static let functionWords: Set<String> = [
        "не", "нельзя", "без", "только", "никаких", "никогда", "ни", "все", "всё", "весь",
        "do", "don't", "dont", "never", "no", "only", "without", "keep", "avoid", "all",
        "nicht", "kein", "keine", "keinen", "nur", "ohne", "ne", "pas", "sans", "jamais", "sin", "nunca", "solo",
        "nie", "bez", "tylko", "не", "ні", "лише", "без", "hiçbir", "sadece",
    ]

    private static func blocks(_ parts: [String?]) -> String {
        parts.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    private static func lines(_ parts: [String?]) -> String {
        parts.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: "\n")
    }

    static func sentence(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.last else { return "" }
        return last.isPunctuation && last != ")" && last != "»" && last != "\"" ? trimmed : trimmed + (usesFullWidth(trimmed) ? "。" : ".")
    }

    /// Часть предложения: без точки на конце.
    static func clause(_ text: String) -> String {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = trimmed.last, ".;。；,".contains(last), !trimmed.hasSuffix("...") { trimmed.removeLast() }
        return trimmed
    }

    private static func usesFullWidth(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x3040...0x30FF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) }
    }

    private static func lowercasedFirst(_ text: String) -> String { text.prefix(1).lowercased() + text.dropFirst() }

    static func fits(_ text: String, _ limit: (characters: Int, lines: Int)?) -> Bool {
        guard let limit else { return true }
        return TextLength.count(text) <= limit.characters && text.split(separator: "\n", omittingEmptySubsequences: false).count <= limit.lines
    }
}
