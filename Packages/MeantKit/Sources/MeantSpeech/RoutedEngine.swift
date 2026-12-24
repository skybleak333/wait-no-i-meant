import AppKit
import Foundation
import MeantCore
import Synchronization

/// Русскую речь распознают две модели, остальные языки — Whisper.
///
/// GigaAM-v4 точнее слышит живую русскую речь и показывает текст по ходу диктовки; Whisper знает термины.
/// Итог — их пословная сверка (`TranscriptFusion`). Язык определяет Whisper по первому куску.
public actor RoutedEngine: SpeechEngine {
    private let russian: any SpeechEngine
    private let general: any SpeechEngine
    private let onlyRussian: Bool

    public init(russian: any SpeechEngine, general: any SpeechEngine, candidateLanguages: [String] = []) {
        self.russian = russian
        self.general = general
        onlyRussian = !candidateLanguages.isEmpty && candidateLanguages.allSatisfy { $0.hasPrefix("ru") }
    }

    /// Быстрая модель первой: живой текст появляется, пока вторая ещё загружается.
    public func load() async throws {
        try await russian.load()
        try await general.load()
    }

    public func unload() async {
        await russian.unload()
        await general.unload()
    }

    public nonisolated func abort() {
        russian.abort()
        general.abort()
    }

    public func detectLanguage(_ samples: [Float], among candidates: [String]) async -> String? {
        if onlyRussian { return "ru" }
        try? await general.load()
        return await general.detectLanguage(samples, among: candidates)
    }

    public func transcribe(_ samples: [Float], options: SpeechOptions) async throws -> SpeechResult {
        if options.preview {
            // Без известного языка черновик показывает Whisper: он хотя бы не напишет немецкую речь кириллицей.
            let engine = onlyRussian || Self.isRussian(options.language) ? russian : general
            return try await engine.transcribe(samples, options: options)
        }
        let started = ContinuousClock.now
        var options = options
        if options.language == nil {
            var audio = samples
            if audio.count < SpeechFormat.sampleRate { audio.append(contentsOf: repeatElement(0, count: SpeechFormat.sampleRate - audio.count)) }
            options.language = await detectLanguage(audio, among: options.candidateLanguages)
        }
        guard Self.isRussian(options.language) else {
            var result = try await general.transcribe(samples, options: options)
            result.processingSeconds = (ContinuousClock.now - started).seconds
            return result
        }
        var result = try await russian.transcribe(samples, options: options)
        do {
            let second = try await general.transcribe(samples, options: options)
            let unknown = await RussianDictionary.unknownWords(in: result.text + " " + second.text)
            result.text = TranscriptFusion.merge(primary: result.text, secondary: second.text) { !unknown.contains($0) }
        } catch SpeechError.cancelled {
            throw SpeechError.cancelled
        } catch {
            // Вторая модель недоступна — первой достаточно.
        }
        result.language = "ru"
        result.processingSeconds = (ContinuousClock.now - started).seconds
        return result
    }

    private static func isRussian(_ language: String?) -> Bool { language?.hasPrefix("ru") == true }
}

/// Системный русский словарь: отличает обычные слова от терминов и названий.
public enum RussianDictionary {
    /// Слова, которых нет в системном русском словаре. Словарь живёт в другом процессе, поэтому спрашиваем асинхронно и не
    /// дольше 0,7 с: зависшая служба не должна останавливать диктовку. Без ответа считаем, что все слова настоящие.
    @Sendable public static func unknownWords(in text: String) async -> Set<String> {
        let words = Set(TranscriptFusion.words(in: text)).filter { word in
            word.count >= 4 && word.unicodeScalars.allSatisfy { (0x400...0x52F).contains($0.value) }
        }
        guard !words.isEmpty else { return [] }
        let line = words.sorted().joined(separator: " ")
        return await withCheckedContinuation { continuation in
            let answer = FirstAnswer(continuation)
            DispatchQueue.main.async {
                let orthography = NSOrthography(dominantScript: "Cyrl", languageMap: ["Cyrl": ["ru"]])
                NSSpellChecker.shared.requestChecking(
                    of: line, range: NSRange(line.startIndex..., in: line), types: NSTextCheckingResult.CheckingType.spelling.rawValue,
                    options: [.orthography: orthography], inSpellDocumentWithTag: 0
                ) { @Sendable _, results, _, _ in
                    answer.give(Set(results.compactMap { Range($0.range, in: line).map { String(line[$0]) } }))
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.7) { answer.give([]) }
        }
    }
}

/// Отдаёт первый ответ: словаря или таймера.
private final class FirstAnswer: Sendable {
    private let continuation: Mutex<CheckedContinuation<Set<String>, Never>?>
    init(_ continuation: CheckedContinuation<Set<String>, Never>) { self.continuation = Mutex(continuation) }
    func give(_ words: Set<String>) {
        let waiting = continuation.withLock { value in
            defer { value = nil }
            return value
        }
        waiting?.resume(returning: words)
    }
}
