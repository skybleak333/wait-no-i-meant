import Foundation

/// Исправления кодом после модели: числа и потерянные мысли.
public enum Restoration {
    /// Маленькая модель иногда портит число: «150» → «50», «8080» → «8088». Если в строке результата стоит
    /// число, которого не было в речи, а в самом похожем предложении речи есть пропавшее число, ставим его.
    public static func restoreNumbers(in draft: TaskDraft, source: String, report: FidelityReport,
                                      language: String?) -> (TaskDraft, [String]) {
        guard !report.invented.isEmpty, !report.missing.isEmpty else { return (draft, []) }
        let invented = Set(report.invented.filter { $0.first?.isNumber == true })
        var missing = Set(report.missing.filter { $0.first?.isNumber == true })
        guard !invented.isEmpty, !missing.isEmpty else { return (draft, []) }
        let sentences = Sentences.split(source).map { (text: $0, stems: Stems.set($0), numbers: Lexed($0, language: language).numbers.map(\.value)) }
        var fixes: [String] = []

        func fix(_ line: String) -> String {
            let lineNumbers = Lexed(line, language: language).numbers.map(\.value).filter { invented.contains($0) }
            guard !lineNumbers.isEmpty else { return line }
            let stems = Stems.set(line)
            guard let best = sentences.max(by: { overlap(stems, $0.stems) < overlap(stems, $1.stems) }),
                  overlap(stems, best.stems) > 0.3 else { return line }
            let candidates = best.numbers.filter { missing.contains($0) }
            guard candidates.count == lineNumbers.count else { return line }
            var result = line
            for (wrong, right) in zip(lineNumbers, candidates) {
                let pattern = try! NSRegularExpression(pattern: "(?<![\\d.,])\(NSRegularExpression.escapedPattern(for: wrong))(?![\\d])")
                result = pattern.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: right)
                missing.remove(right)
                fixes.append("\(wrong) → \(right)")
            }
            return result
        }

        var result = draft
        result.task = fix(result.task)
        for section in sections { result[keyPath: section] = result[keyPath: section].map { .init(fix($0.text), order: $0.order) } }
        return (result, fixes)
    }

    /// То, что модель потеряла, идёт дословно в «Также сказано»: предложения, которые сверка считает
    /// непереданными, и предложения с пропавшими числами и названиями.
    public static func keepLostThoughts(in draft: TaskDraft, source: String, report: FidelityReport,
                                        language: String?) -> TaskDraft {
        // Сомнение, ставшее фактом, тоже возвращаем словами говорящего.
        var lost: [String] = report.fadedThoughts + report.lostHedges
        let missing = report.missing
        if !missing.isEmpty {
            for sentence in Thoughts.split(source) {
                let lexed = Lexed(sentence, language: language)
                let key = Identifiers.key(sentence)
                let hasMissing = missing.contains { detail in
                    detail.first?.isNumber == true ? lexed.numbers.contains { $0.value == detail } || lexed.containsDigits(detail)
                        : key.contains(Identifiers.key(detail))
                }
                if hasMissing, !lost.contains(sentence) { lost.append(sentence) }
            }
        }
        guard !lost.isEmpty else { return draft }
        var result = draft
        let order = Thoughts.split(source)
        let abandoned = abandonedDetails(in: source, language: language)
        for sentence in order where lost.contains(sentence) {
            let cleaned = stripFillers(withoutAbandoned(CorrectionFinder.resolveInline(sentence), abandoned: abandoned))
            guard !cleaned.isEmpty, !result.verbatim.contains(where: { $0.text == cleaned }) else { continue }
            result.verbatim.append(.init(cleaned))
        }
        return result
    }

    /// Маленькая модель склеивает две письменности в одном слове: «МакBook». Возвращаем слово говорящего.
    static func fixMixedScripts(_ text: String, source: String) -> String {
        let words = Lexed(source).words
        var result = text
        let range = NSRange(text.startIndex..., in: text)
        for match in letters.matches(in: text, range: range).reversed() {
            guard let found = Range(match.range, in: text) else { continue }
            let word = String(text[found])
            guard word.contains(where: \.isASCII), word.contains(where: { !$0.isASCII }), !words.contains(word.lowercased()),
                  let spoken = Transliteration.spoken(like: word, in: words), let target = Range(match.range, in: result) else { continue }
            result.replaceSubrange(target, with: word.first?.isUppercase == true ? spoken.prefix(1).uppercased() + spoken.dropFirst() : spoken)
        }
        return result
    }

    private static let letters = try! NSRegularExpression(pattern: "\\p{L}+")

    /// «120000 рублей», когда валюту не называли: число остаётся, валюта — выдумка.
    static func dropUnspokenCurrency(_ text: String, source: String) -> String {
        guard currencyInSpeech.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)) == nil else { return text }
        return currencyAfterNumber.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
    }

    private static let currencyInSpeech = try! NSRegularExpression(
        pattern: "рубл|(?<!\\p{L})руб(?!\\p{L})|доллар|бакс|евро|грив|тенге|злот|₽|\\$|€|£|(?<!\\p{L})(usd|eur|rub|gbp|dollars?|bucks?|euros?|pounds?|dólares|pesos|reais|lira|zł)(?!\\p{L})",
        options: [.caseInsensitive])
    private static let currencyAfterNumber = try! NSRegularExpression(
        pattern: "(?<=\\d|тысяч|миллионов)[ \u{00A0}]?(₽|€|рубл(?:ей|я|ь)|руб\\.?|доллар(?:ов|а)?|евро|USD|EUR|RUB|dollars?|euros?)(?!\\p{L})",
        options: [.caseInsensitive])

    /// «не в канал deploys, а в канал releases», когда от deploys говорящий отказался: остаётся только итог.
    /// Обычное «в Sentry, а не в файл» не трогаем: это сказанный запрет, а не исправление.
    static func dropAbandoned(_ text: String, abandoned: [String]) -> String {
        var result = text
        // «150 000 (ранее упоминалось 200 000)»: история решения в задаче не нужна.
        if !abandoned.isEmpty {
            result = result.replacing(#/\s*\((?i:ранее|раньше|изначально|сначала|вместо|originally|previously|earlier|initially|instead of)[^()]*\)/#, with: "")
        }
        for word in abandoned {
            let name = NSRegularExpression.escapedPattern(for: word)
            let body = "[^,.;:\\n]*?(?<![\\p{L}\\p{N}])\(name)(?![\\p{L}\\p{N}])[^,.;:\\n]*"
            for (pattern, replacement) in [
                (",?\\s*(?:но\\s+|а\\s+)?(?<![\\p{L}])не\\s+\(body),\\s*а\\s+", " "),
                (",?\\s*(?:а|но)\\s+не\\s+\(body)", ""),
                (",?\\s*(?:but\\s+)?(?<![\\p{L}])not\\s+\(body),?\\s*but\\s+", " "),
                (",\\s*(?:and\\s+|but\\s+)?not\\s+\(body)", ""),
                // «на 7 или 10 дней», когда от 7 отказались.
                ("(?<![\\p{L}\\p{N}.,])\(name)\\s+(?:или|чи|or|oder)\\s+(?=\\d)", ""),
            ] {
                result = result.replacingOccurrences(of: pattern, with: replacement, options: [.regularExpression, .caseInsensitive])
            }
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    /// «Поехать в феврале, дней на 7», когда следом «или нет, на 10»: возвращаем фразу без отменённого куска.
    static func withoutAbandoned(_ sentence: String, abandoned: [String]) -> String {
        guard !abandoned.isEmpty else { return sentence }
        let clauses = sentence.components(separatedBy: ", ")
        let kept = clauses.filter { clause in !Lexed(clause).words.contains { abandoned.contains($0) } }
        guard !kept.isEmpty, kept.count < clauses.count else { return sentence }
        let text = kept.joined(separator: ", ")
        return text.last.map { ".!?".contains($0) } == true ? text : text + "."
    }

    /// Числа и названия, которые прозвучали только в отменённой части речи.
    static func abandonedDetails(in source: String, language: String?) -> [String] {
        let lexed = Lexed(source, language: language)
        let retracted = CorrectionFinder.retractedWordIndices(in: lexed.words, boundaries: lexed.boundaryAfter)
        let kept = Set(lexed.words.indices.filter { !retracted.contains($0) }.map { lexed.words[$0] })
        let calendar = CalendarWords.found(in: source)
        return retracted.sorted().map { lexed.words[$0] }.filter { word in
            !kept.contains(word) && (calendar.contains(word) || word.contains(where: \.isNumber) || (word.count >= 3 && word.allSatisfy(\.isASCII)))
        }
    }

    /// Правки текста во всех строках черновика.
    static func polish(_ draft: TaskDraft, source: String, language: String? = nil) -> TaskDraft {
        let abandoned = abandonedDetails(in: source, language: language)
        func fix(_ text: String) -> String {
            dropAbandoned(dropUnspokenCurrency(fixMixedScripts(text, source: source), source: source), abandoned: abandoned)
        }
        var result = draft
        // «Не упоминай среду», «не меньше 40»: ограничение про то, от чего говорящий отказался. Ему в задаче не место.
        result.limits.removeAll { item in
            let words = Lexed(item.text, language: language).words
            return Polarity.isNegated(item.text) && abandoned.contains { words.contains($0) }
        }
        result.task = fix(result.task)
        for section in sections {
            for index in result[keyPath: section].indices { result[keyPath: section][index].text = fix(result[keyPath: section][index].text) }
        }
        return result
    }

    /// Убирает вводные слова-паразиты в начале фразы и междометия внутри. Сами слова говорящего остаются.
    static func stripFillers(_ sentence: String) -> String {
        var text = interjection.stringByReplacingMatches(in: sentence, range: NSRange(sentence.startIndex..., in: sentence), withTemplate: "")
        if let match = leadingFillers.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range, in: text) {
            text.removeSubrange(range)
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = text.first else { return "" }
        return first.uppercased() + text.dropFirst()
    }

    private static let interjection = try! NSRegularExpression(
        pattern: "(?<![\\p{L}])(э-?э+|эм+|мм+|uh+|um+|uhm|erm|äh+m?|euh|eh)(?![\\p{L}])[,.]?\\s*", options: [.caseInsensitive])
    private static let leadingFillers = try! NSRegularExpression(
        pattern: "^\\s*((ну|так|то есть|вот|короче|значит|слушай|смотри|в общем|ладно|окей|okay|ok|so|well|like|yeah|alors|bon|vale|mira|а|и|да)[\\s,.!…-]+)+",
        options: [.caseInsensitive])

    static func overlap(_ a: Set<String>, _ b: Set<String>) -> Double {
        guard !a.isEmpty else { return 0 }
        let shared = a.count { stem in b.contains { Stems.match(stem, $0) } }
        return Double(shared) / Double(a.count)
    }

    static var sections: [WritableKeyPath<TaskDraft, [TaskDraft.Item]>] { [\.context, \.details, \.limits, \.output, \.done] }
}

extension FidelityChecker {
    /// Числа и названия, которые модель должна перенести без изменений. Отменённые говорящим не входят.
    public func exactDetails(in source: String, language: String?, vocabulary: [String] = []) -> [String] {
        let lexed = Lexed(source, language: language)
        let retracted = CorrectionFinder.retractedWordIndices(in: lexed.words, boundaries: lexed.boundaryAfter)
        var details: [String] = []
        for number in lexed.numbers where !retracted.contains(number.index) && !details.contains(number.value) {
            details.append(number.value)
        }
        for name in Identifiers.extract(from: source, script: lexed.dominantScript, vocabulary: vocabulary)
        where !retracted.contains(name.wordIndex) && !details.contains(name.text) {
            details.append(name.text)
        }
        return Array(details.prefix(40))
    }
}
