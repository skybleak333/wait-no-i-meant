import Foundation
import MeantCore
import MeantSpeech

struct EvalCase: Codable {
    var id: String
    var lang: String
    var voice: String?
    var mode: String
    var kind: String
    var outputLanguage: String?
    var input: String
    var must: [String]
    var mustNot: [String]
    var expectLanguage: String
    var notes: String
}

struct EvalOutcome: Codable {
    var id: String
    var mode: String
    var lang: String
    var viaAudio: Bool
    var transcript: String?
    var asrWordErrorRate: Double?
    var audioSeconds: Double?
    var asrComputeSeconds: Double?
    var output: String
    var question: String?
    var keptFacts: Int
    var totalFacts: Int
    var missedFacts: [String]
    var violations: [String]
    var languageOK: Bool
    var detectedLanguage: String?
    var limitOK: Bool
    var characters: Int
    var checkerMissing: [String]
    var checkerInvented: [String]
    var checkerUnsupported: [String]
    var checkerFaded: Int
    var attempts: Int
    var rewriteSeconds: Double
    var firstTokenSeconds: Double
    var tokensPerSecond: Double?
    var error: String?

    var passed: Bool { error == nil && keptFacts == totalFacts && violations.isEmpty && languageOK && limitOK }
}

enum Evaluation {
    static func run(_ options: Options) async throws {
        guard let path = options.positional.first else { return CLI.usage() }
        var cases = try JSONDecoder().decode([EvalCase].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let allCases = cases
        if let only = options.values["only"] { cases = cases.filter { only.split(separator: ",").map(String.init).contains($0.id) } }
        // --resume: продолжить прерванный прогон с того же файла результатов.
        var outcomes: [EvalOutcome] = []
        if options.flags.contains("resume"), let out = options.values["out"],
           let data = try? Data(contentsOf: URL(fileURLWithPath: out)),
           let done = try? JSONDecoder().decode([EvalOutcome].self, from: data) {
            outcomes = done
            let finished = Set(done.map(\.id))
            cases = cases.filter { !finished.contains($0.id) }
        }
        let useAudio = options.flags.contains("audio")
        // Словарь пользователя: подсказка распознаванию и модели, как в настройках приложения.
        let vocabulary = options.values["vocab"].map { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } } ?? []
        let audioDirectory = URL(fileURLWithPath: options.values["audio-dir"] ?? URL(fileURLWithPath: path).deletingLastPathComponent().appending(path: "audio").path)
        try FileManager.default.createDirectory(at: audioDirectory, withIntermediateDirectories: true)

        let server = Environment.server()
        let rewriter = Rewriter(model: server.client(name: "local"), unknownWords: RussianDictionary.unknownWords)
        try await rewriter.prepare()
        let engine = Environment.speechEngine()
        if useAudio { try await engine.load() }

        for item in cases {
            let mode = TargetMode(rawValue: item.mode) ?? .universal
            var transcript: Transcript?
            var source = item.input
            var outcome = EvalOutcome(id: item.id, mode: item.mode, lang: item.lang, viaAudio: false, output: "", keptFacts: 0,
                                      totalFacts: item.must.count, missedFacts: [], violations: [], languageOK: false,
                                      limitOK: true, characters: 0, checkerMissing: [], checkerInvented: [], checkerUnsupported: [],
                                      checkerFaded: 0, attempts: 0, rewriteSeconds: 0, firstTokenSeconds: 0)
            do {
                if useAudio, item.kind == "speech", let voice = item.voice {
                    let audio = try synthesize(item, voice: voice, into: audioDirectory)
                    let samples = try AudioFile.load(audio)
                    let result = try await Commands.feed(samples, engine: engine, language: nil, realtime: false, vocabulary: vocabulary)
                    transcript = result
                    source = result.text
                    outcome.viaAudio = true
                    outcome.transcript = result.text
                    outcome.audioSeconds = result.audioSeconds
                    outcome.asrComputeSeconds = result.processingSeconds
                    outcome.asrWordErrorRate = wordErrorRate(reference: item.input, hypothesis: result.text)
                }
                let request = RewriteRequest(source: source, kind: item.kind == "text" ? .text : .speech, mode: mode,
                                             outputLanguage: item.outputLanguage, sourceLanguage: transcript?.language,
                                             vocabulary: vocabulary)
                let result = try await rewriter.rewrite(request)
                score(result, item, into: &outcome)
            } catch {
                outcome.error = error.localizedDescription
            }
            outcomes.append(outcome)
            print(line(outcome))
            fflush(stdout)
            // Пишем после каждого примера: долгий прогон переживёт обрыв.
            if let out = options.values["out"] { try? save(outcomes, to: out) }
        }
        await server.stop()
        await engine.unload()

        let summary = summarize(outcomes, label: options.values["label"] ?? (useAudio ? "audio" : "text"))
        print(summary)
        if let out = options.values["out"] {
            try save(outcomes, to: out)
            try summary.write(to: URL(fileURLWithPath: out).deletingPathExtension().appendingPathExtension("md"), atomically: true, encoding: .utf8)
            try details(outcomes, cases: allCases).write(to: URL(fileURLWithPath: out).deletingPathExtension().appendingPathExtension("details.md"),
                                                      atomically: true, encoding: .utf8)
        }
    }

    static func save(_ outcomes: [EvalOutcome], to path: String) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes, .sortedKeys]
        try encoder.encode(outcomes).write(to: URL(fileURLWithPath: path))
    }

    static func score(_ result: RewriteResult, _ item: EvalCase, into outcome: inout EvalOutcome) {
        let text = result.text
        outcome.output = text
        outcome.question = result.draft.question
        for pattern in item.must {
            if matches(pattern, text) { outcome.keptFacts += 1 } else { outcome.missedFacts.append(pattern) }
        }
        outcome.violations = item.mustNot.filter { matches($0, text) }
        outcome.detectedLanguage = Rewriter.language(of: result.draft.plainText)
        outcome.languageOK = outcome.detectedLanguage == item.expectLanguage
        if let limit = TargetMode(rawValue: item.mode)?.hardLimit {
            outcome.limitOK = TextLength.count(text) <= limit && text.hasPrefix("/goal ") && !result.overLimit
        }
        outcome.characters = result.characterCount
        outcome.checkerMissing = result.report.missing
        outcome.checkerInvented = result.report.invented
        outcome.checkerUnsupported = result.report.unsupported
        outcome.checkerFaded = result.report.fadedThoughts.count
        outcome.attempts = result.attempts
        outcome.rewriteSeconds = result.totalSeconds
        outcome.firstTokenSeconds = result.firstTokenSeconds
        outcome.tokensPerSecond = result.tokensPerSecond
    }

    static func matches(_ pattern: String, _ text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .anchorsMatchLines]) else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    static func synthesize(_ item: EvalCase, voice: String, into directory: URL) throws -> URL {
        let url = directory.appending(path: "\(item.id).aiff")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        process.arguments = ["-v", voice, "-r", "185", "-o", url.path, item.input]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw SpeechError.captureFailed("say") }
        return url
    }

    static func wordErrorRate(reference: String, hypothesis: String) -> Double {
        func words(_ text: String) -> [String] {
            let lexed = text.lowercased().replacing("ё", with: "е")
            // Для китайского и японского считаем по символам.
            if lexed.unicodeScalars.contains(where: { (0x3040...0x9FFF).contains($0.value) }) {
                return lexed.filter { $0.isLetter || $0.isNumber }.map(String.init)
            }
            return lexed.split { !($0.isLetter || $0.isNumber) }.map(String.init)
        }
        let r = words(reference), h = words(hypothesis)
        guard !r.isEmpty else { return 0 }
        var previous = Array(0...h.count)
        for i in 1...r.count {
            var current = [i] + Array(repeating: 0, count: h.count)
            for j in stride(from: 1, through: h.count, by: 1) {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return Double(previous[h.count]) / Double(r.count)
    }

    static func line(_ o: EvalOutcome) -> String {
        let status = o.passed ? "PASS" : "FAIL"
        var parts = ["\(status) \(o.id) [\(o.mode)] facts \(o.keptFacts)/\(o.totalFacts)"]
        if !o.missedFacts.isEmpty { parts.append("missed \(o.missedFacts)") }
        if !o.violations.isEmpty { parts.append("violations \(o.violations)") }
        if !o.languageOK { parts.append("lang \(o.detectedLanguage ?? "?")") }
        if !o.limitOK { parts.append("LIMIT \(o.characters)") }
        if !o.checkerInvented.isEmpty || !o.checkerUnsupported.isEmpty { parts.append("checker+ \(o.checkerInvented + o.checkerUnsupported)") }
        if let wer = o.asrWordErrorRate { parts.append(String(format: "WER %.2f", wer)) }
        parts.append(String(format: "%.1fs", o.rewriteSeconds))
        if let error = o.error { parts.append("ERROR \(error)") }
        return parts.joined(separator: " · ")
    }

    static func summarize(_ outcomes: [EvalOutcome], label: String) -> String {
        let passed = outcomes.filter(\.passed).count
        let facts = outcomes.reduce(0) { $0 + $1.keptFacts }
        let total = outcomes.reduce(0) { $0 + $1.totalFacts }
        let violations = outcomes.reduce(0) { $0 + $1.violations.count }
        let invented = outcomes.filter { !$0.checkerInvented.isEmpty }.count
        let times = outcomes.filter { $0.error == nil }.map(\.rewriteSeconds).sorted()
        let median = times.isEmpty ? 0 : times[times.count / 2]
        let p90 = times.isEmpty ? 0 : times[min(times.count - 1, Int(Double(times.count) * 0.9))]
        let speeds = outcomes.compactMap(\.tokensPerSecond)
        let wers = outcomes.compactMap(\.asrWordErrorRate)
        var text = """
        # Оценка: \(label)

        - Примеров: \(outcomes.count), прошли все проверки: \(passed)
        - Сохранено фактов: \(facts) из \(total) (\(String(format: "%.1f", 100 * Double(facts) / Double(max(1, total))))%)
        - Нарушений «не должно быть»: \(violations)
        - Примеров, где сверка нашла выдуманные числа или названия: \(invented)
        - Неверный язык результата: \(outcomes.filter { !$0.languageOK }.count)
        - Нарушения лимита /goal: \(outcomes.filter { !$0.limitOK }.count)
        - Время переписывания: медиана \(String(format: "%.1f", median)) с, 90-й процентиль \(String(format: "%.1f", p90)) с
        - Скорость генерации: \(speeds.isEmpty ? "—" : String(format: "%.1f", speeds.reduce(0, +) / Double(speeds.count))) ток/с в среднем

        """
        if !wers.isEmpty {
            let audio = outcomes.compactMap(\.audioSeconds).reduce(0, +)
            let compute = outcomes.compactMap(\.asrComputeSeconds).reduce(0, +)
            text += "- Распознавание: средний WER \(String(format: "%.1f", 100 * wers.reduce(0, +) / Double(wers.count)))%, "
                + "\(String(format: "%.0f", audio)) с звука за \(String(format: "%.0f", compute)) с работы модели "
                + "(в \(String(format: "%.1f", audio / max(compute, 0.01))) раза быстрее реального времени)\n"
        }
        text += "\n| Пример | Режим | Факты | Нарушения | Язык | Лимит | Выдумки (сверка) | Время, с |\n|---|---|---|---|---|---|---|---|\n"
        for o in outcomes {
            text += "| \(o.id) | \(o.mode) | \(o.keptFacts)/\(o.totalFacts) | \(o.violations.isEmpty ? "—" : o.violations.joined(separator: ", ")) | "
                + "\(o.languageOK ? "✓" : "✗ \(o.detectedLanguage ?? "?")") | \(o.limitOK ? "✓" : "✗ \(o.characters)") | "
                + "\((o.checkerInvented + o.checkerUnsupported).isEmpty ? "—" : (o.checkerInvented + o.checkerUnsupported).joined(separator: "; ").replacing("|", with: "/")) | "
                + "\(String(format: "%.1f", o.rewriteSeconds))\(o.error.map { " ERROR: \($0)" } ?? "") |\n"
        }
        return text
    }

    static func details(_ outcomes: [EvalOutcome], cases: [EvalCase]) -> String {
        var text = "# Подробно: вход и результат\n"
        let byID = Dictionary(uniqueKeysWithValues: cases.map { ($0.id, $0) })
        for o in outcomes {
            guard let c = byID[o.id] else { continue }
            text += "\n## \(o.id) · \(o.mode) · \(o.passed ? "PASS" : "FAIL")\n\n_\(c.notes)_\n\n**Вход:**\n\n> \(c.input.prefix(1500))\n\n"
            if let transcript = o.transcript { text += "**Распознано:**\n\n> \(transcript.prefix(1500))\n\n" }
            text += "**Результат (\(o.characters) знаков):**\n\n```text\n\(o.output)\n```\n"
            if let question = o.question { text += "\n**Вопрос:** \(question)\n" }
            if !o.missedFacts.isEmpty { text += "\n**Не найдено:** `\(o.missedFacts.joined(separator: "`, `"))`\n" }
            if !o.violations.isEmpty { text += "\n**Нарушения:** `\(o.violations.joined(separator: "`, `"))`\n" }
        }
        return text
    }
}
