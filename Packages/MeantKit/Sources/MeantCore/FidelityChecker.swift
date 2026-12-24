import Foundation
import NaturalLanguage

/// Итог сверки задачи с диктовкой.
public struct FidelityReport: Codable, Equatable, Sendable {
    /// Точные детали из речи, которых нет в задаче.
    public var missing: [String]
    /// Числа и названия, которых в речи не было.
    public var invented: [String]
    /// Мысли, от которых в задаче почти ничего не осталось.
    public var fadedThoughts: [String]
    /// Строки задачи, для которых в речи нет опоры.
    public var unsupported: [String]
    /// Сказанное с сомнением («кажется, падает около полуночи»), которое в задаче стало утверждением.
    public var lostHedges: [String]
    /// Сколько точных деталей проверено и найдено.
    public var confirmed: Int

    public init(missing: [String] = [], invented: [String] = [], fadedThoughts: [String] = [],
                unsupported: [String] = [], lostHedges: [String] = [], confirmed: Int = 0) {
        self.missing = missing
        self.invented = invented
        self.fadedThoughts = fadedThoughts
        self.unsupported = unsupported
        self.lostHedges = lostHedges
        self.confirmed = confirmed
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        missing = try c.decode([String].self, forKey: .missing)
        invented = try c.decode([String].self, forKey: .invented)
        fadedThoughts = try c.decode([String].self, forKey: .fadedThoughts)
        unsupported = try c.decode([String].self, forKey: .unsupported)
        // В истории, сохранённой до появления поля, его нет.
        lostHedges = try c.decodeIfPresent([String].self, forKey: .lostHedges) ?? []
        confirmed = try c.decode(Int.self, forKey: .confirmed)
    }

    public var isClean: Bool { missing.isEmpty && invented.isEmpty && fadedThoughts.isEmpty && unsupported.isEmpty && lostHedges.isEmpty }
    /// Чем больше, тем хуже. Выдумка опаснее потери: потерю пользователь заметит сам.
    public var penalty: Int { missing.count * 2 + invented.count * 3 + fadedThoughts.count + unsupported.count * 2 + lostHedges.count }
}

/// Сверяет задачу с исходной речью без языковой модели: числа, названия, команды, файлы и мысли целиком.
public struct FidelityChecker: Sendable {
    public init() {}

    /// - Parameter vocabulary: словарь пользователя: такие слова считаются точными деталями.
    /// Сверка разобранного черновика: дополнительно проверяет каждую строку на опору в речи.
    public func check(source: String, draft: TaskDraft, vocabulary: [String] = [], sourceLanguage: String? = nil,
                      resultLanguage: String? = nil) -> FidelityReport {
        var report = check(source: source, result: draft.plainText, vocabulary: vocabulary,
                           sourceLanguage: sourceLanguage, resultLanguage: resultLanguage)
        let sourceText = Lexed(source)
        guard sourceText.dominantScript == Lexed(draft.plainText).dominantScript else { return report }
        let sourceStems = Stems.set(source)
        let sentences = Sentences.split(source).map { (stems: Stems.set($0), negated: Polarity.isNegated($0)) }
        // Запрет в «Ограничениях» должен опираться на запрет в речи о том же: «перенести с вебпака на вайт» не значит
        // «не использовать Webpack 4». По кускам, потому что в речи без точек «не» найдётся всегда.
        let prohibitions = Thoughts.split(source).filter(Prohibition.isSpoken)
        for limit in draft.limits.map(\.text) where Polarity.isNegated(limit) && !Prohibition.isSupported(limit, by: prohibitions) {
            report.unsupported.append(limit)
        }
        for line in [draft.task] + (draft.context + draft.details + draft.limits + draft.output + draft.done).map(\.text)
        where !report.unsupported.contains(line) {
            let stems = Stems.content(line)
            if stems.count >= 3 {
                let supported = stems.count { stem in sourceStems.contains { Stems.match(stem, $0) } }
                if Double(supported) / Double(stems.count) < 0.34 {
                    report.unsupported.append(line)
                    continue
                }
            }
            // Отрицание без отрицания в речи — перевёрнутый смысл: «тесты на PHPUnit» → «не делать тесты».
            // Проверяем каждое предложение строки отдельно: «Что сломается? Код не нужен.» — два разных утверждения.
            for part in Sentences.split(line) where Polarity.isNegated(part) {
                let partStems = Set(Stems.content(part))
                guard partStems.count >= 2 else { continue }
                let best = sentences.max { Polarity.overlap(partStems, $0.stems) < Polarity.overlap(partStems, $1.stems) }
                if let best, Polarity.overlap(partStems, best.stems) >= 0.5, !best.negated,
                   !sentences.contains(where: { $0.negated && Polarity.overlap(partStems, $0.stems) >= 0.3 }) {
                    report.unsupported.append(line)
                    break
                }
            }
        }
        return report
    }

    /// Мысли, из которых пропало слово вне словаря: «макбук или прошку», «легаси». Такие слова — почти всегда названия и
    /// термины, а их потерю по общей доле слов не видно.
    public func thoughtsWithLostTerms(_ terms: Set<String>, source: String, result: String, language: String?) -> [String] {
        guard !terms.isEmpty, Lexed(source).dominantScript == Lexed(result).dominantScript else { return [] }
        let words = Lexed(result).words.flatMap { $0.split(separator: "-").map(String.init) }
        let latin = words.filter { $0.count >= 2 && $0.allSatisfy(\.isASCII) && $0.contains(where: \.isLetter) }
        let lost = terms.filter { term in
            guard !Self.looksLikeVerb(term) else { return false }
            let stem = term.prefix(max(3, min(5, term.count - 1)))
            return !words.contains { $0.hasPrefix(stem) } && !latin.contains { Transliteration.sameSound($0, term) }
        }
        guard !lost.isEmpty else { return [] }
        let text = Lexed(source, language: language)
        let retracted = CorrectionFinder.retractedWordIndices(in: text.words, boundaries: text.boundaryAfter)
        let abandoned = Set(retracted.map { text.words[$0] })
        let thoughts = Thoughts.split(source)
        return thoughts.enumerated().filter { index, _ in
            // «Без копеек. Хотя нет, с копейками» — следующая фраза отменила именно это. А «в феврале, дней на семь.
            // Или нет, на десять» меняет только срок: февраль остаётся.
            guard index + 1 < thoughts.count, CorrectionFinder.startsWithCorrection(thoughts[index + 1]) else { return true }
            let next = Lexed(thoughts[index + 1]).words
            return Lexed(thoughts[index]).words.contains { word in lost.contains(word) && !next.contains { $0.hasPrefix(word.prefix(4)) } }
        }.map(\.element).filter { thought in
            Lexed(thought).words.flatMap { $0.split(separator: "-").map(String.init) }.contains { lost.contains($0) && !abandoned.contains($0) }
        }
    }

    /// «ретраил», «захардкожен»: сленговый глагол модель законно пересказывает обычным.
    private static func looksLikeVerb(_ word: String) -> Bool {
        ["ил", "ила", "или", "ить", "ал", "ала", "али", "ать", "ет", "ит", "ют", "ишь", "ешь", "уй", "ай", "ел", "ела",
         "жен", "жена", "жено", "шен", "чен", "лен", "ван", "вано", "вана", "ся", "сь"].contains { word.hasSuffix($0) }
    }

    public func check(source: String, result: String, vocabulary: [String] = [], sourceLanguage: String? = nil,
                      resultLanguage: String? = nil) -> FidelityReport {
        let sourceText = Lexed(source, language: sourceLanguage)
        let resultText = Lexed(result, language: resultLanguage ?? sourceLanguage)
        let sameScript = sourceText.dominantScript == resultText.dominantScript
        var report = FidelityReport()

        // Числа
        let retracted = CorrectionFinder.retractedWordIndices(in: sourceText.words, boundaries: sourceText.boundaryAfter)
        let resultNumbers = Set(resultText.numbers.map(\.value))
        // «Двести тысяч, хотя нет, сто пятьдесят»: в речи о тысячах «150» значит 150 000.
        let inThousands = sourceText.numbers.contains { shortened($0.value) != nil }
        func shortened(_ value: String) -> String? {
            guard let number = Int(value), number >= 2_000, number.isMultiple(of: 1_000) else { return nil }
            return String(number / 1_000)
        }
        var seen = Set<String>()
        for number in sourceText.numbers where !retracted.contains(number.index) && seen.insert(number.value).inserted {
            // «200 тысяч… максимум 200, хотя нет, 150»: отменили 200, значит, отменили и 200 тысяч.
            if let short = shortened(number.value), sourceText.numbers.contains(where: { $0.value == short && retracted.contains($0.index) }) {
                continue
            }
            if resultNumbers.contains(number.value) || resultText.containsDigits(number.value)
                || (inThousands && resultNumbers.contains(number.value + "000")) {
                report.confirmed += 1
            } else if !sourceText.isRestated(number, retracted: retracted) {
                report.missing.append(number.value)
            }
        }
        // «Двое детей» — это «2 ребёнка». В задаче такое число не требуем, но и выдумкой не считаем.
        let sourceNumbers = Set(sourceText.numbers.map(\.value)).union(sourceText.words.compactMap(NumberWords.collective))
        for value in resultNumbers.sorted()
        where !sourceNumbers.contains(value) && !sourceText.containsDigits(value) && !sourceText.couldSum(to: value)
            && !(inThousands && shortened(value).map(sourceNumbers.contains) == true)
            && !(value == "1" && sourceText.words.contains(where: NumberWords.ones.contains)) {
            report.invented.append(value)
        }

        // Названия, файлы, команды
        let sourceNames = Identifiers.extract(from: source, script: sourceText.dominantScript, vocabulary: vocabulary)
        let resultKey = Identifiers.key(result)
        let asian = { (text: String) in text.unicodeScalars.contains { (0x3040...0x9FFF).contains($0.value) } }
        for name in sourceNames where !(asian(name.text) && asian(result)) {
            if resultKey.contains(Identifiers.key(name.text)) {
                report.confirmed += 1
            } else if !retracted.contains(name.wordIndex) {
                report.missing.append(name.text)
            }
        }
        // В китайском и японском название слито с фразой: «Windowsはまだいらない». Ищем латиницу внутри.
        if asian(source), asian(result) {
            for run in source.split(whereSeparator: { !($0.isASCII && ($0.isLetter || $0.isNumber || "._-/".contains($0))) }).map(String.init)
            where run.count >= 3 && run.contains(where: \.isLetter) && !resultKey.contains(Identifiers.key(run)) && !report.missing.contains(run) {
                report.missing.append(run)
            }
        }
        let sourceKey = Identifiers.key(source)
        for name in Identifiers.extract(from: result, script: resultText.dominantScript, vocabulary: vocabulary) {
            let key = Identifiers.key(name.text)
            // У слова из двух письменностей («Laravel-приложение») сверяем латинскую часть.
            let latin = name.text.unicodeScalars.contains { (0x400...0x52F).contains($0.value) }
                ? String(name.text.unicodeScalars.filter { $0.isASCII }.map(Character.init)) : name.text
            guard !sourceKey.contains(key), !Transliteration.contains(latin, in: sourceText.words) else { continue }
            // Полное имя вместо разговорного: «postgres» → PostgreSQL.
            if sourceText.words.contains(where: { $0.count >= 5 && $0.allSatisfy(\.isASCII) && latin.lowercased().hasPrefix($0) }) { continue }
            // Немецкие сложные слова: «PDF aus einem Ordner» → «PDF-Dateien».
            if (resultLanguage ?? sourceLanguage)?.hasPrefix("de") == true, name.text.contains("-"),
               name.text.split(separator: "-").contains(where: { $0.count >= 3 && sourceKey.contains(Identifiers.key(String($0))) }) { continue }
            // В китайском и японском нет пробелов: «在React项目里…» приходит одним словом. Сверяем только латиницу внутри.
            if name.text.unicodeScalars.contains(where: { (0x3040...0x9FFF).contains($0.value) }) {
                let runs = name.text.split { !($0.isASCII && ($0.isLetter || "._-/".contains($0))) }.map(String.init).filter { $0.count >= 2 }
                report.invented += runs.filter { !sourceKey.contains(Identifiers.key($0)) }
                continue
            }
            report.invented.append(name.text)
        }

        // Мысли целиком. Между разными письменностями слова не сравнить — там полагаемся на точные детали.
        // И между языками одной письменности тоже: «archivo» и «file» — не потеря, а перевод.
        let translated = sourceLanguage.map { source in resultLanguage.map { source.prefix(2) != $0.prefix(2) } ?? false } ?? false
        if sameScript, !translated {
            report.fadedThoughts = fadedThoughts(source: source, result: result)
            report.lostHedges = lostHedges(source: source, result: result, faded: report.fadedThoughts)
        }
        return report
    }

    /// Сомнение, которое в задаче стало фактом. Смотрим только мысли, которые в задаче есть: пропавшие ловит `fadedThoughts`.
    private func lostHedges(source: String, result: String, faded: [String]) -> [String] {
        let lines = result.split(whereSeparator: \.isNewline).map(String.init).filter { !$0.isEmpty }
        let lineStems = lines.map(Stems.set)
        var lost: [String] = []
        for thought in Thoughts.split(source) where !faded.contains(thought) && Hedge.isHedged(thought) {
            let stems = Stems.set(thought)
            guard stems.count >= 2 else { continue }
            // «Не уверен», «не знаю» сказаны прямо: в задаче обязана быть строка о том же с сомнением. Доли слов здесь мало —
            // «может база, может API, я не уверен» пропадало, если в тот же кусок попали уцелевшие «10 секунд».
            if Hedge.isExplicit(thought) {
                if !lines.indices.contains(where: { Hedge.isSoftened(lines[$0]) && Polarity.overlap(stems, lineStems[$0]) >= 0.3 }) { lost.append(thought) }
                continue
            }
            let covering = lines.indices.filter { Polarity.overlap(stems, lineStems[$0]) >= 0.4 }
            guard !covering.isEmpty, !covering.contains(where: { Hedge.isSoftened(lines[$0]) }) else { continue }
            lost.append(thought)
        }
        return lost
    }

    private func fadedThoughts(source: String, result: String) -> [String] {
        let resultStems = Stems.set(result)
        // «на питоне, иногда докер» в речи и «Python», «Docker» в задаче — одно и то же.
        let latin = Set(Lexed(result).words.filter { $0.count >= 3 && $0.allSatisfy(\.isASCII) && $0.contains(where: \.isLetter) })
        var faded: [String] = []
        let sentences = Thoughts.split(source)
        for (index, sentence) in sentences.enumerated() {
            let stems = Stems.content(sentence)
            guard stems.count >= 3, !CorrectionFinder.isMostlyCorrection(sentence) else { continue }
            // «…ретраил три раза. Нет, подожди, пять» — первую фразу отменила следующая, её отсутствие не потеря.
            if index + 1 < sentences.count, CorrectionFinder.startsWithCorrection(sentences[index + 1]) { continue }
            let spoken = Lexed(sentence).words.filter { !$0.allSatisfy(\.isASCII) }
            let respelled = spoken.isEmpty ? 0 : latin.count { name in spoken.contains { Transliteration.sameSound(name, $0) } }
            let kept = min(stems.count, stems.count { stem in resultStems.contains { Stems.match(stem, $0) } } + respelled)
            // Фраза, от которой осталось меньше 40%, обычно потеряна: «Something changed last week». Кусок речи не длиннее
            // 14 слов, поэтому мягкий порог нужен только настоящим длинным предложениям с вводными оборотами.
            let threshold = stems.count <= 8 ? 0.4 : 0.25
            if Double(kept) / Double(stems.count) < threshold { faded.append(sentence) }
        }
        return faded
    }
}

// MARK: - Разбор текста

struct Lexed {
    enum Script { case latin, cyrillic, other }

    var words: [String]
    var numbers: [(value: String, index: Int)]
    var dominantScript: Script
    /// Индексы слов, после которых стоит граница фразы: запятая, точка, двоеточие и т. п.
    var boundaryAfter: Set<Int> = []

    init(_ text: String, language: String? = nil) {
        // «50 000» и «50 000» — одно число.
        let grouped = text.replacing(/(\d{1,3})[ \u{00A0}\u{202F}](\d{3})(?!\d)/) { "\($0.1)\($0.2)" }
        let raw = grouped.lowercased()
            .split { !($0.isLetter || $0.isNumber || "'’.,:-_/!?;".contains($0)) }
        var cleaned: [String] = []
        for token in raw {
            let word = token.trimmingCharacters(in: CharacterSet(charactersIn: ".,:-/'’!?;"))
            if word.isEmpty {
                if !cleaned.isEmpty { boundaryAfter.insert(cleaned.count - 1) }
                continue
            }
            cleaned.append(word)
            if let last = token.last, ".,:;!?".contains(last) { boundaryAfter.insert(cleaned.count - 1) }
        }
        words = cleaned
        var latin = 0, cyrillic = 0, other = 0
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            switch scalar.value {
            case 0x41...0x24F: latin += 1
            case 0x400...0x52F: cyrillic += 1
            default: other += 1
            }
        }
        // Русская техническая речь полна латиницы, поэтому кириллице достаточно четверти текста.
        dominantScript = other > latin + cyrillic ? .other : cyrillic * 3 > latin ? .cyrillic : .latin
        numbers = NumberWords.extract(from: words, language: language).map { (value: $0.value, index: $0.index) }
    }

    /// Число могло слиться с единицей измерения или войти в составное: «30s», «8080:80».
    func containsDigits(_ value: String) -> Bool {
        words.contains { word in
            word.split { !$0.isNumber && $0 != "." }.contains { $0 == value }
        }
    }

    /// «двадцать» и «пять» по отдельности — не выдумка для «25».
    func couldSum(to value: String) -> Bool {
        guard let target = Int(value) else { return false }
        let values = numbers.compactMap { Int($0.value) }
        return zip(values, values.dropFirst()).contains { $0 + $1 == target || $0 * $1 == target }
    }

    /// Число повторено позже в исправленном виде: последняя версия важнее.
    func isRestated(_ number: (value: String, index: Int), retracted: Set<Int>) -> Bool {
        numbers.contains { $0.value == number.value && retracted.contains($0.index) }
    }
}

/// Находит слова, от которых говорящий отказался: «три… нет, пять».
enum CorrectionFinder {
    private static let markers: [[String]] = [
        ["нет"], ["точнее"], ["вернее"], ["ой"], ["погоди"], ["подожди"], ["стоп"], ["хотя", "нет"], ["а", "нет"], ["то", "есть", "нет"],
        ["не", "так"], ["или", "нет"], ["or", "no"], ["чи", "ні"], ["oder", "nein"], ["лучше"], ["давай", "лучше"], ["передумал"], ["передумала"], ["исправлюсь"], ["отмена"], ["забудь"], ["поправка"],
        ["actually"], ["no", "wait"], ["wait"], ["sorry"], ["i", "mean"], ["scratch", "that"], ["rather"], ["make", "it"], ["or", "rather"], ["no"],
        ["ні"], ["точніше"], ["краще"], ["nein"], ["besser"], ["quatsch"], ["moment"], ["non"], ["plutôt"], ["enfin"], ["perdón"], ["mejor"], ["digo"],
        ["não"], ["melhor"], ["aliás"], ["anzi"], ["meglio"], ["nie"], ["raczej"], ["hayır"], ["daha", "doğrusu"], ["yok"],
    ]

    /// Слова перед маркером исправления в пределах той фразы, которую исправляют: от маркера назад до
    /// предыдущей запятой или точки, не больше 8 слов. «в Slack уведомление, в канал deploys, хотя нет» отменяет
    /// только «в канал deploys».
    static func retractedWordIndices(in words: [String], boundaries: Set<Int> = []) -> Set<Int> {
        var result = Set<Int>()
        for index in words.indices {
            for marker in markers where words[index...].starts(with: marker) {
                // «или нет», «если нет, то оставить»: одиночное «нет» здесь не отмена.
                if marker.count == 1, ["нет", "no", "ні", "nein"].contains(marker[0]), index > 0,
                   ["или", "если", "or", "if", "чи", "якщо", "oder", "wenn"].contains(words[index - 1]) { continue }
                // «или нет» отменяет сказанное, только если дальше звучит замена: «на семь. Или нет, на десять».
                // «Стоит ли переходить или нет» ничего не отменяет.
                if marker.count == 2, ["или", "or", "чи", "oder"].contains(marker[0]) {
                    let after = words[min(index + 2, words.count)..<min(index + 6, words.count)]
                    guard !NumberWords.extract(from: Array(after)).isEmpty else { continue }
                }
                var position = index - 1
                while position >= 0, index - position <= 8 {
                    if position < index - 1, boundaries.contains(position) { break }
                    result.insert(position)
                    position -= 1
                }
                // «нет, не три, а пять»: отрицаемое слово сразу после маркера тоже отменено.
                let after = index + marker.count
                if after + 1 < words.count, ["не", "not", "nicht", "pas", "no"].contains(words[after]) {
                    result.insert(after + 1)
                }
            }
        }
        // «не X, а Y» без отдельного маркера.
        for index in words.indices where words[index] == "не" && index + 2 < words.count {
            if words[(index + 2)...min(index + 4, words.count - 1)].contains("а") { result.insert(index + 1) }
        }
        return result
    }

    static func startsWithCorrection(_ sentence: String) -> Bool {
        let words = Lexed(sentence).words
        return markers.contains { words.starts(with: $0) }
    }

    /// Убирает из фразы отменённую часть: «в канал deploys, хотя нет, в канал releases» → «в канал releases».
    static func resolveInline(_ sentence: String) -> String {
        var clauses = sentence.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        var index = 1
        while index < clauses.count {
            let words = Lexed(clauses[index]).words
            if !words.isEmpty, words.allSatisfy({ markerWords.contains($0) }) {
                clauses.removeSubrange((index - 1)...index)
                index = max(1, index - 1)
            } else {
                index += 1
            }
        }
        var result = clauses.joined(separator: ",").trimmingCharacters(in: .whitespaces)
        if let first = result.first, first.isLowercase, sentence.first?.isUppercase == true {
            result = first.uppercased() + result.dropFirst()
        }
        return result
    }

    private static let markerWords: Set<String> = Set(markers.flatMap { $0 }).union(["подожди", "погоди", "блин", "ой", "wait", "hmm", "эм"])

    static func isMostlyCorrection(_ sentence: String) -> Bool {
        let words = Lexed(sentence).words
        return markers.contains { words.starts(with: $0) } || markers.contains { marker in
            marker.count > 1 && words.indices.contains { words[$0...].starts(with: marker) }
        }
    }
}

/// Названия, пути, команды и всё, что нельзя пересказать своими словами.
enum Identifiers {
    struct Name: Equatable {
        var text: String
        var wordIndex: Int
    }

    static func extract(from text: String, script: Lexed.Script, vocabulary: [String]) -> [Name] {
        let vocabularyKeys = Set(vocabulary.map(key).filter { $0.count > 1 })
        var names: [Name] = []
        var seen = Set<String>()
        let tokens = text.split(whereSeparator: \.isWhitespace).map {
            String($0).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?…\"'«»“”„()[]{}<>*`"))
        }.filter { !$0.isEmpty }
        // В нелатинском тексте три и больше латинских слов подряд — английская фраза, а не термин.
        var inPhrase = Array(repeating: false, count: tokens.count)
        if script != .latin {
            var start = 0
            while start < tokens.count {
                var end = start
                while end < tokens.count, isLatinWord(tokens[end]) { end += 1 }
                if end - start >= 3 { for index in start..<end { inPhrase[index] = true } }
                start = max(end, start + 1)
            }
        }
        for (wordIndex, word) in tokens.enumerated() {
            if inPhrase[wordIndex], !looksTechnical(word), !vocabularyKeys.contains(key(word)) { continue }
            guard isIdentifier(word, script: script, startsSentence: false, vocabulary: vocabularyKeys) else { continue }
            if seen.insert(key(word)).inserted { names.append(Name(text: word, wordIndex: wordIndex)) }
        }
        return names
    }

    private static func isIdentifier(_ word: String, script: Lexed.Script, startsSentence: Bool, vocabulary: Set<String>) -> Bool {
        guard word.unicodeScalars.contains(where: { $0.isASCII && $0.properties.isAlphabetic }) else { return false }
        guard !SectionWords.contains(word.lowercased()) else { return false }
        if vocabulary.contains(key(word)) { return true }
        // Латиница внутри кириллицы, китайского и т. п. почти всегда термин.
        if script != .latin { return key(word).count >= 2 }
        // В латинском тексте термин выдаёт форма: camelCase, snake_case, путь, расширение, аббревиатура.
        if word.contains("/") || word.contains("_") || word.contains(where: \.isNumber) { return true }
        if word.wholeMatch(of: /[\w-]+\.[a-z]{1,5}/) != nil { return true }
        let body = word.dropFirst()
        if body.contains(where: \.isUppercase) { return true }
        return false
    }

    /// Ключ сравнения: «docker-compose», «Docker Compose» и «docker compose» — одно и то же.
    /// В слове из двух письменностей («Linux-задачу») ключом служит латинская часть.
    static func key(_ text: String) -> String {
        let scalars = text.lowercased().unicodeScalars.filter { $0.properties.isAlphabetic || $0.properties.numericType != nil }
        let latin = scalars.filter { $0.isASCII }
        let mixed = latin.count > 0 && latin.count < scalars.count && scalars.contains { (0x400...0x52F).contains($0.value) }
        return String((mixed ? latin : scalars).map(Character.init))
    }

    static func isLatinWord(_ word: String) -> Bool {
        word.unicodeScalars.contains { $0.isASCII && $0.properties.isAlphabetic }
            && !word.unicodeScalars.contains { $0.properties.isAlphabetic && !$0.isASCII }
    }

    /// Похоже на код или название: заглавные внутри, цифры, точка, слэш, подчёркивание.
    static func looksTechnical(_ word: String) -> Bool {
        word.contains(where: { $0.isNumber || "/_.".contains($0) }) || word.dropFirst().contains(where: \.isUppercase)
            || (word.first?.isUppercase == true && word.count > 1)
    }

    /// Заголовки разделов сами по себе не выдумка.
    private static let SectionWords: Set<String> = ["goal", "context", "constraints", "output", "requirements", "task", "done", "when", "/goal"]
}

/// «ларавел» и «Laravel»: распознавание часто пишет термины кириллицей, модель возвращает им нормальный вид.
enum Transliteration {
    /// Латинское название и слово кириллицей звучат одинаково. Слишком короткие («id», «une») сравнить нельзя: это не совпадение.
    static func sameSound(_ name: String, _ word: String) -> Bool {
        guard word.unicodeScalars.contains(where: { (0x400...0x52F).contains($0.value) }) else { return false }
        return skeleton(name.lowercased()).count >= 2 && contains(name, in: [word])
    }

    /// Слово речи, которое звучит так же: «МакBook» → «макбук».
    static func spoken(like word: String, in words: [String]) -> String? {
        let target = skeleton(latin(word.lowercased()))
        guard target.count >= 2 else { return nil }
        return words.first { skeleton(latin($0)) == target }
    }

    static func contains(_ name: String, in words: [String]) -> Bool {
        let target = skeleton(name.lowercased())
        guard target.count >= 2 else { return true }
        // «рест-дрестом» — два слова: части через дефис сравниваем по отдельности.
        let candidates = words.flatMap { $0.split(separator: "-").map(String.init) }.map { skeleton(latin($0)) }
        for start in candidates.indices {
            var joined = ""
            for end in start..<min(start + 4, candidates.count) {
                joined += candidates[end]
                if joined == target || (target.count >= 4 && close(joined, target)) { return true }
                // «постгрес» — разговорное начало полного имени PostgreSQL.
                if joined.count >= 5, target.hasPrefix(joined), target.count - joined.count <= 2 { return true }
            }
        }
        return false
    }

    /// Согласный скелет: гласные в заимствованиях плавают сильнее всего.
    private static func skeleton(_ text: String) -> String {
        var result = ""
        for character in text.replacing("ph", with: "f").replacing("ck", with: "k").replacing("sh", with: "s")
            // «c» перед e, i, y читается как «с»: legacy — «легаси», service — «сервис», cache — «кеш».
            .replacing("ch", with: "c").replacing("ce", with: "se").replacing("ci", with: "si").replacing("cy", with: "sy")
            .replacing("th", with: "t").replacing("qu", with: "kv").replacing("x", with: "ks") {
            let mapped: Character = switch character {
            case "c", "q": "k"
            case "w": "v"
            case "z": "s"
            case "j": "d"
            case "g": "g"
            default: character
            }
            guard mapped.isLetter || mapped.isNumber, !"aeiouyh".contains(mapped) else { continue }
            if result.last != mapped { result.append(mapped) }
        }
        return result
    }

    private static func latin(_ word: String) -> String {
        word.applyingTransform(.toLatin, reverse: false)?.folding(options: .diacriticInsensitive, locale: nil).lowercased()
            .replacing("dz", with: "d").replacing("ʹ", with: "")
            // «й» латиницей — j, а в скелете j значит «дж»: «шопифай» не совпало бы с Shopify.
            .replacing("j", with: "y") ?? word
    }

    /// Допускает одну правку.
    private static func close(_ a: String, _ b: String) -> Bool {
        guard abs(a.count - b.count) <= 1 else { return false }
        let first = Array(a), second = Array(b)
        var i = 0, j = 0, edits = 0
        while i < first.count, j < second.count {
            if first[i] == second[j] { i += 1; j += 1; continue }
            edits += 1
            if edits > 1 { return false }
            if first.count > second.count { i += 1 } else if first.count < second.count { j += 1 } else { i += 1; j += 1 }
        }
        return edits + (first.count - i) + (second.count - j) <= 1
    }
}

/// Есть ли в фразе отрицание. Нужна, чтобы заметить запрет, которого говорящий не произносил.
enum Polarity {
    private static let words: Set<String> = [
        "не", "нельзя", "нет", "никогда", "никаких", "ни", "без", "ні", "нема",
        "not", "don't", "dont", "doesn't", "never", "no", "without", "avoid", "nothing",
        "nicht", "kein", "keine", "keinen", "ohne", "nie", "ne", "pas", "sans", "jamais", "sin", "nunca", "nada",
        "bez", "żadnych", "değil", "yok", "asla", "olmadan",
    ]
    private static let cjk = ["不", "别", "沒", "没", "無", "无", "ない", "なし", "しない", "いらない"]

    static func isNegated(_ text: String) -> Bool {
        let lower = text.lowercased()
        if cjk.contains(where: lower.contains) { return true }
        if lower.contains("do not") || lower.contains("must not") || lower.contains("should not") { return true }
        let tokens = lower.split { !($0.isLetter || $0 == "'" || $0 == "’") }.map { $0.replacingOccurrences(of: "’", with: "'") }
        return tokens.contains { words.contains($0) || $0.hasSuffix("n't") } || tokens.contains { $0.hasPrefix("dürf") && lower.contains("nicht") }
    }

    static func overlap(_ line: Set<String>, _ sentence: Set<String>) -> Double {
        guard !line.isEmpty else { return 0 }
        return Double(line.count { stem in sentence.contains { Stems.match(stem, $0) } }) / Double(line.count)
    }
}

enum Sentences {
    static func split(_ text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex)
            .map { text[$0].trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

/// Смысловые куски речи для сверки. Распознаватель иногда отдаёт минуту речи без единой точки: тогда всё — одно
/// «предложение», в задаче всегда найдётся четверть его слов, и потерянный пункт не виден. Длинное предложение
/// режем по связкам («и», «то есть», «ещё») на куски до 14 слов.
enum Thoughts {
    static let maxWords = 14
    static let minWords = 4

    static func split(_ text: String) -> [String] {
        Sentences.split(text).flatMap(splitBeforeDigits).flatMap(chunk)
    }

    /// «…тёмной темы. 3 варианта.» — NLTokenizer не ставит границу перед цифрой.
    static func splitBeforeDigits(_ sentence: String) -> [String] {
        let characters = Array(sentence)
        var parts: [String] = []
        var current = ""
        for index in characters.indices {
            current.append(characters[index])
            if ".!?".contains(characters[index]), index + 2 < characters.count,
               characters[index + 1].isWhitespace, characters[index + 2].isNumber {
                parts.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { parts.append(tail) }
        return parts
    }

    static func chunk(_ sentence: String) -> [String] {
        let words = sentence.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count > maxWords + 4 else { return [sentence] }
        var chunks: [String] = []
        var current: [String] = []
        for (index, word) in words.enumerated() {
            let lower = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
            let next = index + 1 < words.count ? words[index + 1].lowercased() : ""
            let joiner = joiners.contains(lower) || (lower == "то" && next.hasPrefix("есть"))
            let afterPause = current.last?.last.map { ",;:—".contains($0) } ?? false
            if current.count >= minWords, joiner || afterPause || current.count >= maxWords {
                chunks.append(current.joined(separator: " "))
                current = []
            }
            current.append(word)
        }
        if !current.isEmpty { chunks.append(current.joined(separator: " ")) }
        // «и роли тоже потом» само по себе слишком коротко, чтобы сверить, и пропало бы молча: приклеиваем к соседу.
        var merged: [String] = []
        for chunk in chunks {
            if let last = merged.last, Stems.content(chunk).count < 3 || Stems.content(last).count < 3 {
                merged[merged.count - 1] = last + " " + chunk
            } else {
                merged.append(chunk)
            }
        }
        return merged
    }

    private static let joiners: Set<String> = [
        "и", "а", "но", "да", "вот", "ещё", "еще", "также", "короче", "значит", "ну", "хотя",
        "і", "та", "й", "ще", "and", "but", "so", "also", "then", "oh", "plus", "und", "aber", "auch",
        "y", "pero", "también", "et", "mais", "aussi", "e", "ma", "anche", "i", "ale", "też", "ve", "ama",
    ]
}

/// «Без кода», «sans code», «ohne Cloud»: предмет запрета. Фраза слишком коротка, чтобы её потерю заметила сверка мыслей.
enum Exclusions {
    private static let pattern = try! NSRegularExpression(
        pattern: "(?<!\\p{L})(?:без|sans|ohne|without|sin|senza|bez|sem|no)\\s+(\\p{L}{3,})", options: [.caseInsensitive])
    /// «Без проблем», «no wait»: обороты, а не запреты.
    private static let idioms: Set<String> = [
        "проблем", "разницы", "понятия", "меня", "него", "неё", "этого", "problem", "problems", "wait", "actually", "sorry", "idea", "need", "longer",
        "one", "matter", "doubt", "problème", "doute", "probleme", "problemas", "duda", "embargo", "problemów", "więc", "not", "new", "the", "más",
    ]

    static func found(in text: String) -> Set<String> {
        Set(pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            Range(match.range(at: 1), in: text).map { text[$0].lowercased() }
        }.filter { !idioms.contains($0) })
    }
}

/// На том ли языке написана задача. Сверяем построчно: модель бывает переключается на середине.
enum OutputLanguage {
    static func matches(_ draft: TaskDraft, expected: String?) -> Bool {
        guard let expected = expected?.prefix(2).lowercased() else { return true }
        return ([draft.task] + (draft.context + draft.details + draft.limits + draft.output + draft.done).map(\.text)).allSatisfy { matches($0, expected: expected) }
    }

    static func matches(_ line: String, expected: String) -> Bool {
        var latin = 0, cyrillic = 0, asian = 0
        for scalar in line.unicodeScalars where scalar.properties.isAlphabetic {
            switch scalar.value {
            case 0x400...0x52F: cyrillic += 1
            case 0x3040...0x30FF, 0x3400...0x9FFF, 0xAC00...0xD7AF: asian += 1
            default: latin += 1
            }
        }
        guard latin + cyrillic + asian >= 12 else { return true }
        // Техническая строка бывает почти вся из латиницы: «Не трогай src/Services/PaymentService.php». Поэтому ловим
        // только чужую письменность, а не нехватку своей; латинские строки в кириллической задаче не ошибка.
        switch expected {
        case "ru", "uk", "bg", "be", "sr": return asian == 0
        case "zh", "ja", "ko": return asian * 3 >= cyrillic * 3 + 1 || (cyrillic == 0 && asian > 0) || (cyrillic == 0 && latin < 25)
        default: return cyrillic * 4 < latin + cyrillic && asian * 4 < latin + asian
        }
    }
}

/// Месяцы, дни недели и «завтра»: точные детали, хотя и обычные слова.
enum CalendarWords {
    private static let stems = [
        "январ", "феврал", "март", "апрел", "июн", "июл", "август", "сентябр", "октябр", "ноябр", "декабр",
        "понедельник", "вторник", "четверг", "пятниц", "суббот", "воскресен", "завтра", "послезавтра",
        "january", "february", "april", "june", "july", "august", "september", "october", "november", "december",
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "tomorrow",
        "січн", "січен", "лютого", "лютому", "березн", "березен", "квітн", "квітен", "травн", "травен", "червн", "червен", "липн", "липен",
        "серпн", "серпен", "вересн", "вересен", "жовтн", "жовтен", "листопад", "грудн", "груден", "понеділ", "вівтор", "четвер", "п'ятниц", "субот", "неділ",
        "januar", "februar", "märz", "juni", "juli", "oktober", "dezember", "montag", "dienstag", "mittwoch", "donnerstag", "freitag", "samstag", "sonntag", "morgen",
    ]
    private static let exact: Set<String> = ["мая", "май", "мае", "среду", "среды", "среде"]

    static func found(in text: String) -> Set<String> {
        Set(Lexed(text).words.filter { word in
            exact.contains(word) || (word.count >= 4 && stems.contains { word.hasPrefix($0) && word.count <= $0.count + 4 })
        })
    }
}

/// Запреты и отложенное в речи: опора для раздела «Ограничения».
enum Prohibition {
    private static let cues = [
        "оставь", "оставить", "кроме", "потом", "позже", "только", "избегай", "хватит", "запрещ", "пока", "отложи", "лишь",
        "leave", "later", "only", "except", "skip", "avoid", "keep", "for now", "nur", "später", "außer", "seulement", "plus tard", "sauf",
        "solo", "después", "más tarde", "salvo", "excepto", "só", "depois", "dopo", "tranne", "tylko", "później", "oprócz",
        "sadece", "sonra", "hariç", "лише", "тільки", "пізніше", "крім", "залиш",
    ]
    /// Сам глагол запрета ничего не говорит о предмете.
    private static let verbs = ["использ", "трога", "тронь", "дела", "меня", "измен", "предла", "добав", "нужн", "должн",
                                "use", "touch", "chan", "modi", "must", "shou"]

    static func isSpoken(_ text: String) -> Bool {
        let lower = text.lowercased()
        return Polarity.isNegated(text) || cues.contains(where: lower.contains)
    }

    static func isSupported(_ limit: String, by thoughts: [String]) -> Bool {
        let stems = Stems.content(limit).filter { stem in !verbs.contains { stem.hasPrefix($0) } }
        let latin = Lexed(limit).words.filter { $0.count >= 3 && $0.allSatisfy(\.isASCII) && !verbs.contains(String($0.prefix(4))) }
        guard !stems.isEmpty || !latin.isEmpty else { return true }
        return thoughts.contains { thought in
            let words = Lexed(thought).words
            return stems.contains { stem in Stems.set(thought).contains { Stems.match(stem, $0) } }
                || latin.contains { Transliteration.contains($0, in: words) }
        }
    }
}

/// Сомнение говорящего. Голое «может» не считаем: чаще это «может сделать», чем «возможно».
enum Hedge {
    private static let spoken = [
        "не уверен", "не уверена", "наверное", "может быть", "возможно", "кажется", "вроде бы", "по-моему", "не знаю", "я думаю",
        "если получится", "если можно", "не помню", "не впевнений", "мабуть", "можливо", "здається",
        "not sure", "i think", "maybe", "might", "probably", "possibly", "i guess", "perhaps", "if possible", "not certain", "i don't know",
        "vielleicht", "ich glaube", "wahrscheinlich", "nicht sicher", "quizás", "quizá", "tal vez", "no estoy seguro", "creo que",
        "peut-être", "pas sûr", "je crois", "je pense", "forse", "non sono sicuro", "credo", "może", "chyba", "nie jestem pewien",
        "talvez", "não tenho certeza", "acho que", "belki", "galiba", "emin değilim", "sanırım",
    ]
    /// Как сомнение звучит в задаче: «возможная причина», «предположительно», «не критично».
    private static let written = spoken + [
        "возможн", "предполож", "не провер", "провер", "вероятн", "подозр", "не исключ", "под вопросом", "не точно", "неизвестно", "неясно", "не критич", "желательно",
        "по возможности", "или", "likely", "unclear", "unknown", "suspect", "seems", "appears", "possible", "optional",
        "ideally", "nice to have", "not critical", " or ",
    ]

    private static let explicit = [
        "не уверен", "не знаю", "не точно", "не проверял", "не помню", "not sure", "i don't know", "not certain", "haven't checked",
        "не впевнений", "не знаю", "nicht sicher", "weiß nicht", "no estoy seguro", "no sé", "pas sûr", "je ne sais pas", "nie jestem pewien", "nie wiem",
    ]
    static func isExplicit(_ text: String) -> Bool { contains(explicit, in: text) }
    static func isHedged(_ text: String) -> Bool { contains(spoken, in: text) || isExplicit(text) }
    static func isSoftened(_ text: String) -> Bool { contains(written, in: text) }

    private static func contains(_ phrases: [String], in text: String) -> Bool {
        let lower = " " + text.lowercased().replacing("ё", with: "е") + " "
        return phrases.contains { phrase in
            guard let range = lower.range(of: phrase.replacing("ё", with: "е")) else { return false }
            // Начало фразы — на границе слова: «наверное» не должно находиться внутри «понаверное».
            let before = lower[lower.index(before: range.lowerBound)]
            return !before.isLetter
        }
    }
}

/// Грубые основы слов: достаточно, чтобы сопоставить «падает» и «падении».
enum Stems {
    static func set(_ text: String) -> Set<String> { Set(content(text)) }

    static func content(_ text: String) -> [String] {
        var result: [String] = []
        // «дев-сервер» и «дев сервер» — одни и те же слова.
        let words = Lexed(text).words.flatMap { $0.split(separator: "-").map(String.init) }
        // Короткие слова тоже значат: «бот», «лог», «баг». Служебные трёхбуквенные перечислены.
        for word in words where word.count >= 3 && !fillers.contains(word) && !short.contains(word) && (word.count > 3 || word.allSatisfy(\.isLetter)) {
            let stem = String(word.prefix(max(min(4, word.count), min(7, word.count - 2))))
            if !result.contains(stem) { result.append(stem) }
        }
        return result
    }

    static func match(_ a: String, _ b: String) -> Bool {
        let length = min(a.count, b.count, 5)
        return a.prefix(length) == b.prefix(length)
    }

    private static let short: Set<String> = [
        "как", "что", "это", "где", "они", "так", "вот", "для", "при", "без", "или", "его", "еще", "ещё", "уже", "там", "тут", "нет", "все", "всё",
        "мне", "нас", "нам", "вас", "вам", "вы", "был", "она", "оно", "раз", "под", "над", "про", "чем", "кто", "тем", "тот", "эта", "эти", "эту", "сам",
        "мой", "моя", "наш", "ваш", "эти", "ней", "них", "ним", "ему", "вон", "ага", "два", "две", "три", "пять", "мол", "лишь", "быть", "той", "том", "тех", "чей",
        "the", "and", "for", "not", "you", "are", "was", "but", "can", "has", "had", "its", "our", "out", "one", "two", "all", "any", "how", "who", "why",
        "may", "let", "get", "got", "use", "too", "now", "see", "say", "his", "her", "him", "she", "did", "yes", "way", "off", "own", "per", "via", "etc",
        "der", "die", "das", "und", "ist", "ein", "den", "dem", "des", "mit", "von", "auf", "aus", "bei", "nur", "wir", "sie", "ich", "man", "wie", "was", "zum", "zur",
        "les", "des", "une", "est", "que", "qui", "pas", "sur", "par", "aux", "ces", "ses", "mes", "los", "las", "por", "con", "del", "una", "uno", "más",
        "che", "per", "non", "gli", "dei", "sul", "jak", "ale", "czy", "nie", "dla", "pod", "bez", "bir", "ama", "için", "ile", "var", "yok", "або", "але", "щоб", "вже",
    ]

    private static let fillers: Set<String> = [
        "нашим", "нашей", "нашего", "нашу", "наша", "наши", "наших", "короче", "значит", "типа", "получается", "условно", "главное", "самое", "например", "расскажу", "рассказать", "объясню",
        "долго", "вообще", "просто", "смотри", "слушай", "говоря", "самое", "этот", "этого", "этой", "этом", "эту",
        "чтобы", "чтоб", "который", "которая", "которые", "которое", "потом", "потому", "также", "тоже", "ладно", "давай", "допустим",
        "наверное", "может", "можно", "нужно", "надо", "хочу", "хотел", "хотела", "будет", "было", "были", "есть", "если", "когда",
        "сейчас", "такой", "такую", "такая", "такое", "такие", "штука", "штуку", "собственно", "вроде", "кстати", "ещё", "только", "очень",
        "like", "just", "really", "basically", "actually", "know", "mean", "okay", "well", "that", "this", "with", "have", "want", "need",
        "would", "should", "could", "there", "they", "then", "them", "also", "maybe", "kind", "sort", "stuff", "thing", "things", "gonna", "from",
        "about", "some", "what", "when", "where", "which", "because", "please", "your", "into", "will", "make",
    ]
}
