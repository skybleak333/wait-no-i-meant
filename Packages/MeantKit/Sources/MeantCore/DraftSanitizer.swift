import Foundation

/// Чистит ответ модели кодом, без второго запроса.
///
/// Маленькие локальные модели повторяют одну мысль в двух разделах, придумывают «готово, когда»
/// и задают вопрос, которого не было. Эти ошибки узнаются по форме, поэтому их убирает код.
public enum DraftSanitizer {
    /// Доля слов строки, которая должна найтись в речи, чтобы раздел «Готово, когда» или «Вид ответа» остался.
    static let strictSupport = 0.6

    public static func clean(_ draft: TaskDraft, source: String) -> TaskDraft {
        var result = draft
        result.task = collapseRepeats(result.task)
        let sameScript = Lexed(source).dominantScript == Lexed(draft.plainText).dominantScript
        let sourceStems = Stems.set(source)

        func strongly(_ item: TaskDraft.Item) -> Bool {
            guard sameScript else { return true }
            let stems = Stems.content(item.text)
            guard !stems.isEmpty else { return true }
            let supported = stems.count { stem in sourceStems.contains { Stems.match(stem, $0) } }
            return Double(supported) / Double(stems.count) >= strictSupport
        }

        result.done = result.done.filter(strongly)
        result.output = result.output.filter(strongly)
        // «Готово, когда» и «Вид ответа» модель любит придумывать. Без слов об этом в речи строки уходят в требования,
        // где повтор уберёт дедупликация ниже, а новое не потеряется.
        // «Готово, когда: Готово, когда есть отчёт» — заголовок раздела уже это говорит.
        for index in result.done.indices {
            let text = result.done[index].text.replacing(#/^(?i)(готово|считается готовым|считать готовым|готовность считается|done|the task is done|завершено),? (когда|если|when|once)[:,]? /#, with: "")
            result.done[index].text = text.prefix(1).uppercased() + text.dropFirst()
        }
        let folded = source.lowercased()
        // «В конце напиши, что изменил» — просьба об ответе, а не условие готовности.
        let reports = result.done.filter { item in Cues.report.contains { item.text.lowercased().contains($0) } }
        result.done.removeAll { reports.contains($0) }
        result.output += reports
        if !Cues.done.contains(where: folded.contains) {
            result.details += result.done
            result.done = []
        }
        if !Cues.output.contains(where: folded.contains) {
            result.details += result.output
            result.output = []
        }
        if let question = result.question, !(question.contains("?") || question.contains("？")) {
            result.question = nil
        }

        // Повторы: одна мысль — одна строка. Запрет остаётся в «Ограничениях», остальное — где встретилось впервые.
        let order: [WritableKeyPath<TaskDraft, [TaskDraft.Item]>] = [\.limits, \.context, \.details, \.output, \.done]
        var sections = order.map { _ in [TaskDraft.Item]() }
        var kept: [(section: Int, index: Int, footprint: Footprint)] = []
        let taskFootprint = Footprint(result.task)
        for (sectionIndex, section) in order.enumerated() {
            for var item in result[keyPath: section] {
                item.text = collapseRepeats(item.text)
                let footprint = Footprint(item.text)
                if section != \.limits, footprint.isCovered(by: taskFootprint) { continue }
                if kept.contains(where: { $0.footprint.isDuplicate(of: footprint) || footprint.isCovered(by: $0.footprint) }) { continue }
                // Строка повторяет уже взятую и добавляет к ней причину: полная формулировка встаёт на место прежней.
                if let position = kept.firstIndex(where: { $0.footprint.isCovered(by: footprint) }) {
                    let previous = kept[position]
                    sections[previous.section][previous.index].text = item.text
                    kept[position].footprint = footprint
                    continue
                }
                kept.append((sectionIndex, sections[sectionIndex].count, footprint))
                sections[sectionIndex].append(item)
            }
        }
        for (index, section) in order.enumerated() {
            // Пункт из одного слова без чисел и названий — обрывок вроде «The», а не требование.
            var items = sections[index].filter { !isFragment($0.text) }
            // Нумерация без дыр: после удаления повторов «1, 3, 4» становится «1, 2, 3».
            if items.contains(where: { $0.order != nil }) {
                var next = 1
                for position in items.indices where items[position].order != nil {
                    items[position].order = next
                    next += 1
                }
            }
            result[keyPath: section] = items
        }
        return result
    }

    enum Cues {
        static let done = [
            "готов", "считаем", "пока не", "до тех пор", "в конце", "в итоге", "критери", "заверш", "проход", "зелён", "зелен",
            "поки не", "в кінці", "done", "finish", "until", "complete", "pass", "green", "succeed",
            "fertig", "erledigt", "abgeschlossen", "bis alle", "terminé", "fini", "jusqu", "listo", "terminad", "hasta que",
            "gotowe", "dopóki", "zakończ", "bitti", "tamam", "完成", "直到", "完了", "まで",
        ]
        static let report = ["напиши", "расскажи", "покажи", "доложи", "опиши", "write me", "tell me", "show me", "summarize", "report back"]
        static let output = [
            "ответ", "объясни", "поясни", "покажи", "списк", "таблиц", "коротк", "кратк", "подробн", "формат", "в виде", "сравни",
            "пиши", "answer", "explain", "list", "table", "format", "short", "brief", "bullet", "compare", "show me", "give me",
            "erklär", "liste", "kurz", "tabelle", "expliqu", "court", "explica", "lista", "breve", "wyjaśnij", "krótko",
            "açıkla", "kısa", "解释", "列表", "简短", "説明", "一覧", "簡潔",
        ]
    }

    /// Убирает строки без опоры в речи — последняя линия защиты от выдумок.
    public static func dropUnsupported(_ draft: TaskDraft, lines: [String]) -> TaskDraft {
        guard !lines.isEmpty else { return draft }
        let banned = Set(lines)
        var result = draft
        for section in [\TaskDraft.context, \.details, \.limits, \.output, \.done] as [WritableKeyPath<TaskDraft, [TaskDraft.Item]>] {
            result[keyPath: section].removeAll { banned.contains($0.text) }
        }
        return result
    }

    static func isFragment(_ text: String) -> Bool {
        let words = text.split { !$0.isLetter && !$0.isNumber }
        guard words.count < 2 else { return false }
        return !text.contains(where: \.isNumber) && Identifiers.extract(from: text, script: Lexed(text).dominantScript, vocabulary: []).isEmpty
    }

    /// «A. A.» → «A.»: модель иногда дважды повторяет одно предложение в строке.
    static func collapseRepeats(_ text: String) -> String {
        let sentences = Sentences.split(text)
        guard sentences.count > 1 else { return text }
        var seen: [String] = []
        var output: [String] = []
        for sentence in sentences {
            let key = Identifiers.key(sentence)
            if seen.contains(key) { continue }
            seen.append(key)
            output.append(sentence)
        }
        return output.count == sentences.count ? text : output.joined(separator: " ")
    }

    /// Смысловой отпечаток строки: основы слов, числа и названия.
    struct Footprint {
        var stems: Set<String>
        var exact: Set<String>

        init(_ text: String) {
            stems = Set(Stems.content(text))
            let lexed = Lexed(text)
            exact = Set(lexed.numbers.map(\.value))
                .union(Identifiers.extract(from: text, script: lexed.dominantScript, vocabulary: []).map { Identifiers.key($0.text) })
        }

        func overlap(with other: Footprint) -> Double {
            guard !stems.isEmpty else { return 0 }
            let shared = stems.count { stem in other.stems.contains { Stems.match(stem, $0) } }
            return Double(shared) / Double(stems.count)
        }

        /// Строка целиком повторяет задачу: все её слова, числа и названия уже там.
        func isCovered(by task: Footprint) -> Bool {
            stems.count >= 2 && exact.isSubset(of: task.exact) && overlap(with: task) >= 0.85
        }

        func isDuplicate(of other: Footprint) -> Bool {
            guard stems.count >= 2, other.stems.count >= 2 else { return false }
            return exact == other.exact && overlap(with: other) >= 0.75 && other.overlap(with: self) >= 0.75
        }
    }
}
