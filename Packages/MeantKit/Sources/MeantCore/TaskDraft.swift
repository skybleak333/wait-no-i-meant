import Foundation

/// Смысл диктовки, разложенный по полочкам. Формат под платформу собирает `TaskRenderer`.
public struct TaskDraft: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var text: String
        /// Номер шага, если пользователь сам задал порядок.
        public var order: Int?

        public init(_ text: String, order: Int? = nil) {
            self.text = text
            self.order = order
        }
    }

    public var task: String
    public var context: [Item]
    public var details: [Item]
    public var limits: [Item]
    public var output: [Item]
    public var done: [Item]
    /// Сказанное, что модель не смогла передать: идёт дословно, чтобы ничего не потерялось.
    public var verbatim: [Item] = []
    /// Короткий вопрос пользователю, если речь допускает два разных толкования.
    public var question: String?

    public init(task: String = "", context: [Item] = [], details: [Item] = [], limits: [Item] = [],
                output: [Item] = [], done: [Item] = [], question: String? = nil) {
        self.task = task
        self.context = context
        self.details = details
        self.limits = limits
        self.output = output
        self.done = done
        self.question = question
    }

    public var isEmpty: Bool { task.isEmpty && allItems.isEmpty }
    public var allItems: [Item] { context + details + limits + output + done + verbatim }
    /// Весь текст задачи без вопроса — для проверки на потери и выдумки.
    public var plainText: String { ([task] + allItems.map(\.text)).joined(separator: "\n") }
}

public enum DraftSection: String, CaseIterable, Sendable {
    case task = "TASK"
    case context = "CONTEXT"
    case details = "DETAILS"
    case limits = "LIMITS"
    case output = "OUTPUT"
    case done = "DONE"
    case question = "ASK"
}

/// Разбирает ответ модели. Терпимо относится к обрыву на полуслове: используется и для потокового показа.
public enum DraftParser {
    public static func parse(_ raw: String) -> TaskDraft {
        var draft = TaskDraft()
        var section: DraftSection?
        let rawLines = raw.split(separator: "\n", omittingEmptySubsequences: true)
        for (index, rawLine) in rawLines.enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            // Поток оборвался на начале заголовка («LIM»): это ещё не текст.
            if index == rawLines.count - 1, !raw.hasSuffix("\n"), couldBeHeader(line), header(in: line) == nil { continue }
            if let (found, rest) = header(in: line) {
                section = found
                if !rest.isEmpty { add(rest, to: found, in: &draft) }
            } else if let section {
                add(line, to: section, in: &draft)
            } else if !couldBeHeader(line) {
                // Модель начала без заголовка — считаем это задачей, а не теряем.
                section = .task
                add(line, to: .task, in: &draft)
            }
        }
        return draft
    }

    private static func header(in line: String) -> (DraftSection, String)? {
        for section in DraftSection.allCases {
            guard line.hasPrefix(section.rawValue + ":") else { continue }
            let rest = line.dropFirst(section.rawValue.count + 1).trimmingCharacters(in: .whitespaces)
            return (section, rest)
        }
        return nil
    }

    private static func couldBeHeader(_ line: String) -> Bool {
        DraftSection.allCases.contains { ($0.rawValue + ":").hasPrefix(line) }
    }

    private static func add(_ line: String, to section: DraftSection, in draft: inout TaskDraft) {
        switch section {
        case .task: draft.task = draft.task.isEmpty ? strip(line).text : draft.task + " " + strip(line).text
        case .question:
            let text = strip(line).text
            guard !isPlaceholder(text) else { return }
            draft.question = [draft.question, text].compactMap(\.self).joined(separator: " ")
        case .context: append(line, to: &draft.context)
        case .details: append(line, to: &draft.details)
        case .limits: append(line, to: &draft.limits)
        case .output: append(line, to: &draft.output)
        case .done: append(line, to: &draft.done)
        }
    }

    private static func append(_ line: String, to items: inout [TaskDraft.Item]) {
        let item = strip(line)
        guard !item.text.isEmpty, !isPlaceholder(item.text) else { return }
        guard !items.contains(where: { $0.text == item.text }) else { return }
        items.append(item)
    }

    private static func strip(_ line: String) -> TaskDraft.Item {
        if let match = line.prefixMatch(of: /(\d{1,2})[.)]\s+/) {
            return .init(String(line[match.range.upperBound...]).trimmingCharacters(in: .whitespaces), order: Int(match.1))
        }
        if let match = line.prefixMatch(of: /[-*•–]\s+/) {
            return .init(String(line[match.range.upperBound...]).trimmingCharacters(in: .whitespaces))
        }
        return .init(line == "-" ? "" : line)
    }

    /// «нет», «none», «—» вместо пустого раздела.
    private static func isPlaceholder(_ text: String) -> Bool {
        let folded = text.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .-—–()[]"))
        return folded.isEmpty || ["none", "n/a", "нет", "не указано", "отсутствует", "отсутствуют", "null", "not specified",
                                     "none specified", "none mentioned", "no constraints", "not mentioned", "не указаны", "не указана", "нет ограничений",
                                     "не вказано", "keine", "keine angegeben", "aucune", "aucun", "ninguna", "ninguno", "brak", "yok", "无", "なし"].contains(folded)
    }
}
