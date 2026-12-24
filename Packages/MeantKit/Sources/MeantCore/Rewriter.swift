import Foundation
import NaturalLanguage

public struct RewriteRequest: Sendable {
    public var source: String
    public var kind: SourceKind
    public var mode: TargetMode
    /// `nil` — язык речи.
    public var outputLanguage: String?
    /// Язык речи, если его определил распознаватель.
    public var sourceLanguage: String?
    public var vocabulary: [String]
    public var clarification: String?

    public init(source: String, kind: SourceKind = .speech, mode: TargetMode, outputLanguage: String? = nil,
                sourceLanguage: String? = nil, vocabulary: [String] = [], clarification: String? = nil) {
        self.source = source
        self.kind = kind
        self.mode = mode
        self.outputLanguage = outputLanguage
        self.sourceLanguage = sourceLanguage
        self.vocabulary = vocabulary
        self.clarification = clarification
    }
}

public struct RewriteResult: Sendable, Equatable {
    public var text: String
    public var draft: TaskDraft
    public var report: FidelityReport
    public var language: String?
    public var attempts: Int
    /// Текст превышает лимит платформы даже после сокращения.
    public var overLimit: Bool
    public var firstTokenSeconds: Double
    public var totalSeconds: Double
    public var outputTokens: Int
    public var cachedTokens: Int?
    public var tokensPerSecond: Double?
    public var raw: String

    public var characterCount: Int { TextLength.count(text) }

    public init(text: String, draft: TaskDraft, report: FidelityReport, language: String?, attempts: Int, overLimit: Bool,
                firstTokenSeconds: Double, totalSeconds: Double, outputTokens: Int, cachedTokens: Int?, tokensPerSecond: Double?,
                raw: String) {
        self.text = text
        self.draft = draft
        self.report = report
        self.language = language
        self.attempts = attempts
        self.overLimit = overLimit
        self.firstTokenSeconds = firstTokenSeconds
        self.totalSeconds = totalSeconds
        self.outputTokens = outputTokens
        self.cachedTokens = cachedTokens
        self.tokensPerSecond = tokensPerSecond
        self.raw = raw
    }
}

public enum RewriteProgress: Sendable {
    case draft(TaskDraft)
    case checking
    case repairing
    case shortening
}

/// Превращает речь в задачу: модель заполняет разделы, код собирает текст, сверка ловит потери и выдумки,
/// при проблемах — одна попытка исправления, побеждает вариант с меньшим штрафом.
public actor Rewriter {
    private let model: any LanguageModel
    private let checker = FidelityChecker()
    public var maxRepairs = 1
    /// Слова, которых нет в словаре языка. Словарь — системный, поэтому его даёт приложение.
    private let unknownWords: (@Sendable (String) async -> Set<String>)?

    public init(model: any LanguageModel, unknownWords: (@Sendable (String) async -> Set<String>)? = nil) {
        self.model = model
        self.unknownWords = unknownWords
    }

    public func prepare() async throws { try await model.prepare() }

    /// Прогрев, пока человек говорит: модель загружена, неизменная часть запроса уже посчитана и лежит в кэше.
    /// Первый токен настоящего ответа приходит без ожидания обработки ~1100 токенов инструкции.
    public func warmUp(mode: TargetMode, outputLanguage: String?) async {
        let messages = PromptBuilder.messages(source: "…", kind: .speech, mode: mode, outputLanguage: outputLanguage)
        let options = GenerationOptions(maxTokens: 1, temperature: 0)
        do {
            for try await _ in model.stream(messages, options: options) {}
        } catch {}
    }

    public func rewrite(_ request: RewriteRequest,
                        progress: @escaping @Sendable (RewriteProgress) -> Void = { _ in }) async throws -> RewriteResult {
        let started = ContinuousClock.now
        var usage = Usage()
        // Язык по тексту надёжнее языка, который назвал распознаватель: на плохом звуке Whisper принимает
        // испанскую речь за английскую, а текст расшифровки всё равно испанский.
        let sourceLanguage = Self.language(of: request.source) ?? request.sourceLanguage.map { String($0.prefix(2)) }
        let outputLanguage = request.outputLanguage ?? sourceLanguage
        // Числа словами → цифрами: модель копирует «150», а не пересказывает «сто пятьдесят».
        let rawSource = request.clarification.map { request.source + "\n" + $0 } ?? request.source
        let source = NumberWords.normalize(rawSource, language: sourceLanguage)
        let exact = checker.exactDetails(in: source, language: sourceLanguage, vocabulary: request.vocabulary)
        var messages = PromptBuilder.messages(source: NumberWords.normalize(request.source, language: sourceLanguage),
                                              kind: request.kind, mode: request.mode, outputLanguage: outputLanguage,
                                              vocabulary: request.vocabulary, exactDetails: exact,
                                              clarification: request.clarification)
        let budget = min(2_048, max(256, source.count / 2 + 200))
        var terms = sourceLanguage == "ru" && outputLanguage == "ru" ? await unknownWords?(source) ?? [] : []
        // «В феврале», «до среды»: одно слово, которое меняет всю задачу, а по доле слов его потерю не видно.
        // То же с «без кода», «sans code»: запрет из одного слова.
        if sourceLanguage == outputLanguage { terms.formUnion(CalendarWords.found(in: source).union(Exclusions.found(in: source))) }
        func check(_ draft: TaskDraft) -> FidelityReport {
            var report = checker.check(source: source, draft: draft, vocabulary: request.vocabulary,
                                       sourceLanguage: sourceLanguage, resultLanguage: outputLanguage)
            report.fadedThoughts += checker.thoughtsWithLostTerms(terms, source: source, result: draft.plainText, language: sourceLanguage)
                .filter { !report.fadedThoughts.contains($0) }
            return report
        }
        func settle(_ raw: String) -> (TaskDraft, FidelityReport) {
            var draft = Restoration.polish(DraftSanitizer.clean(DraftParser.parse(raw), source: source), source: source,
                                            language: sourceLanguage)
            var report = check(draft)
            // Строку без опоры в речи убираем сразу: ради неё не стоит гонять модель второй раз.
            if !report.unsupported.isEmpty {
                draft = DraftSanitizer.dropUnsupported(draft, lines: report.unsupported)
                report = check(draft)
            }
            let (restored, fixes) = Restoration.restoreNumbers(in: draft, source: source, report: report, language: sourceLanguage)
            guard !fixes.isEmpty else { return (draft, report) }
            draft = restored
            return (draft, check(draft))
        }

        var raw = usage.add(try await Self.generate(model: model, messages, budget: budget, live: true, progress: progress))
        var (draft, report) = settle(raw)
        guard !draft.task.isEmpty else { throw draft.isEmpty ? LanguageModelError.emptyAnswer : LanguageModelError.malformedAnswer }
        progress(.checking)
        var attempts = 1

        // Повторный запрос стоит секунд, поэтому только ради выдумки, которую код не убрал сам. Повтор ради потерянных
        // мыслей проверяли 21.12.2026: время почти вдвое больше, фактов столько же (eval/results/c1-chaotic, r14-text).
        var repairs = 0
        // Маленькая модель иногда отвечает на языке примеров из инструкции, а не на языке речи.
        var wrongLanguage = !OutputLanguage.matches(draft, expected: outputLanguage)
        while !(report.invented.isEmpty && report.unsupported.isEmpty) || wrongLanguage, repairs < maxRepairs {
            repairs += 1
            attempts += 1
            progress(.repairing)
            let conversation = messages + PromptBuilder.repair(previous: raw, report: report, language: wrongLanguage ? outputLanguage : nil)
            let retry = usage.add(try await Self.generate(model: model, conversation, budget: budget, live: false, progress: progress))
            let (retryDraft, retryReport) = settle(retry)
            guard !retryDraft.task.isEmpty else { break }
            let fixedLanguage = wrongLanguage && OutputLanguage.matches(retryDraft, expected: outputLanguage)
            if fixedLanguage || (!wrongLanguage && retryReport.penalty < report.penalty) {
                wrongLanguage = false
                raw = retry
                draft = retryDraft
                report = retryReport
                progress(.draft(draft))
            }
        }

        // Потерянное возвращаем дословно: лучше сырая фраза, чем пропавшее требование.
        if !report.missing.isEmpty || !report.fadedThoughts.isEmpty || !report.lostHedges.isEmpty {
            draft = Restoration.keepLostThoughts(in: draft, source: source, report: report, language: sourceLanguage)
            report = check(draft)
        }

        let language = outputLanguage ?? Self.language(of: draft.plainText)
        var text = TaskRenderer.render(draft, for: request.mode, language: language)
        var overLimit = false
        if let limit = request.mode.hardLimit, TextLength.count(text) > limit {
            for _ in 0..<2 where TextLength.count(text) > limit {
                attempts += 1
                progress(.shortening)
                messages = messages + PromptBuilder.shorten(previous: raw, limit: limit - 200)
                let shorter = usage.add(try await Self.generate(model: model, messages, budget: budget, live: false, progress: progress))
                var (shorterDraft, shorterReport) = settle(shorter)
                guard !shorterDraft.task.isEmpty else { break }
                shorterDraft.verbatim = draft.verbatim
                shorterReport = check(shorterDraft)
                // Сокращение не имеет права терять точные детали.
                guard shorterReport.missing.count <= report.missing.count else { continue }
                raw = shorter
                draft = shorterDraft
                report = shorterReport
                text = TaskRenderer.render(draft, for: request.mode, language: language)
            }
            overLimit = TextLength.count(text) > limit
        }

        let total = ContinuousClock.now - started
        let firstToken = usage.firstToken.map { $0 - started } ?? total
        return RewriteResult(text: text, draft: draft, report: report, language: language, attempts: attempts,
                             overLimit: overLimit, firstTokenSeconds: firstToken.seconds,
                             totalSeconds: total.seconds, outputTokens: usage.outputTokens, cachedTokens: usage.cached,
                             tokensPerSecond: usage.speed, raw: raw)
    }

    private struct Usage {
        var firstToken: ContinuousClock.Instant?
        var outputTokens = 0
        var cached: Int?
        var speed: Double?

        mutating func add(_ pass: Pass) -> String {
            if firstToken == nil { firstToken = pass.firstToken }
            if speed == nil { speed = pass.stats.tokensPerSecond }
            outputTokens += pass.stats.outputTokens ?? 0
            if cached == nil { cached = pass.stats.cachedTokens }
            return pass.raw
        }
    }

    private struct Pass: Sendable {
        var raw = ""
        var firstToken: ContinuousClock.Instant?
        var stats = GenerationStats()
    }

    private static func generate(model: any LanguageModel, _ conversation: [ChatMessage], budget: Int, live: Bool,
                                 progress: @Sendable (RewriteProgress) -> Void) async throws -> Pass {
        var pass = Pass()
        let options = GenerationOptions(maxTokens: budget, temperature: 0, grammar: DraftGrammar.gbnf)
        for try await event in model.stream(conversation, options: options) {
            try Task.checkCancellation()
            switch event {
            case .text(let piece):
                if pass.firstToken == nil { pass.firstToken = .now }
                pass.raw += piece
                if live { progress(.draft(DraftParser.parse(pass.raw))) }
            case .finished(let stats):
                pass.stats = stats
            }
        }
        return pass
    }

    /// Язык текста. В русской речи с английскими терминами латиницы бывает больше кириллицы,
    /// поэтому при заметной доле кириллицы язык определяется только по кириллическим словам.
    public static func language(of text: String) -> String? {
        var cyrillic = 0, total = 0
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            total += 1
            if (0x400...0x52F).contains(scalar.value) { cyrillic += 1 }
        }
        guard total > 0 else { return nil }
        let recognizer = NLLanguageRecognizer()
        if cyrillic * 5 >= total {
            let words = text.split { !$0.isLetter && $0 != "'" && $0 != "’" && $0 != "-" }
                .filter { $0.unicodeScalars.contains { (0x400...0x52F).contains($0.value) } }
            // Короткий русский текст с терминами системный определитель принимает за казахский. Буквы надёжнее: без «ә», «қ», «ң»
            // казахского не бывает, без «і», «ї», «є» — украинского, а с «ы», «э», «ё» — болгарского.
            let letters = Set(text.lowercased())
            func has(_ alphabet: String) -> Bool { !letters.isDisjoint(with: alphabet) }
            var possible: [NLLanguage] = [.russian]
            if has("іїєґ") { possible.append(.ukrainian) }
            if has("әғқңұһі") { possible.append(.kazakh) }
            if has("өү") { possible.append(.mongolian) }
            if !has("ыэё") { possible.append(.bulgarian) }
            recognizer.languageConstraints = possible
            recognizer.processString(words.joined(separator: " "))
            let best = recognizer.languageHypotheses(withMaximum: 1).max { $0.value < $1.value }
            return best.map { String($0.key.rawValue.prefix(2)) } ?? "ru"
        }
        recognizer.processString(text)
        guard let best = recognizer.languageHypotheses(withMaximum: 3).max(by: { $0.value < $1.value }),
              best.value > 0.3 else { return nil }
        return String(best.key.rawValue.prefix(2))
    }
}

extension Duration {
    public var seconds: Double {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
