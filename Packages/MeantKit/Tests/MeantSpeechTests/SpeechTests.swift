import Foundation
import Testing
@testable import MeantSpeech

@Suite("Нарезка по паузам")
struct PauseSegmenterTests {
    /// Кадры VAD по 32 мс: `speech` секунд речи, затем `pause` секунд тишины.
    func frames(speech: Double, pause: Double) -> [Float] {
        Array(repeating: 0.9, count: Int(speech / VoiceActivityFrame.seconds))
            + Array(repeating: 0.05, count: Int(pause / VoiceActivityFrame.seconds))
    }

    @Test func shortPauseInShortSegmentDoesNotCut() {
        var segmenter = PauseSegmenter()
        #expect(segmenter.append(frames(speech: 5, pause: 0.5)).isEmpty)
    }

    @Test func longEnoughSegmentCutsInsidePause() throws {
        var segmenter = PauseSegmenter()
        let cuts = segmenter.append(frames(speech: 11, pause: 0.8))
        let cut = try #require(cuts.first)
        let seconds = Double(cut.frames.count) * VoiceActivityFrame.seconds
        #expect(seconds > 11 && seconds < 11.8, "режем посередине паузы, хвост слова цел")
    }

    @Test func nonStopSpeechIsCutBeforeWhisperWindow() throws {
        var segmenter = PauseSegmenter()
        let cuts = segmenter.append(frames(speech: 40, pause: 0))
        let first = try #require(cuts.first)
        #expect(Double(first.frames.count) * VoiceActivityFrame.seconds <= 27.1, "кусок короче окна Whisper в 30 с")
    }

    @Test func leadingSilenceIsSkippedAndTailIsReturned() throws {
        var segmenter = PauseSegmenter()
        _ = segmenter.append(Array(repeating: 0.01, count: 300) + frames(speech: 3, pause: 0.2))
        let finished = segmenter.finish()
        let tail = try #require(finished)
        #expect(tail.frames.lowerBound > 250)
    }

    @Test func silenceOnlyGivesNothing() {
        var segmenter = PauseSegmenter()
        _ = segmenter.append(Array(repeating: 0.01, count: 500))
        let finished = segmenter.finish()
        #expect(finished == nil)
    }
}

@Suite("Подсказка распознавателю")
struct SpeechPromptTests {
    @Test func vocabularyComesFirstAndIsBounded() {
        let terms = (0..<200).map { "Term\($0)" }
        let prompt = SpeechPrompt.make(vocabulary: terms, previousText: "", language: "ru")
        #expect(prompt.hasPrefix("Term0, Term1"))
        #expect(prompt.count <= SpeechPrompt.vocabularyLimit + 1 + (SpeechPrompt.verbatimSeeds["ru"]?.count ?? 0) + 1)
        #expect(prompt.hasSuffix(SpeechPrompt.verbatimSeeds["ru"]!), "в начале диктовки — образец дословной речи")
    }

    @Test func previousTextTailIsCutOnWordBoundary() {
        let previous = String(repeating: "слово ", count: 100)
        let prompt = SpeechPrompt.make(vocabulary: [], previousText: previous, language: "ru")
        #expect(prompt.count <= SpeechPrompt.contextLimit)
        #expect(prompt.hasPrefix("слово"))
    }
}

@Suite("Журнал записи")
struct RecordingJournalTests {
    @Test func survivesRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "meant-journal-\(UUID().uuidString).pcm")
        let journal = try RecordingJournal(url: url)
        journal.append([0, 0.5, -0.5, 1])
        journal.close()
        let samples = try RecordingJournal.read(url)
        #expect(samples.count == 4)
        #expect(abs(samples[1] - 0.5) < 0.001)
        journal.discard()
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}

/// Проверка на настоящей модели Whisper: запускается, только если модель уже скачана.
enum LocalModels {
    static let whisper = URL(fileURLWithPath: NSHomeDirectory() + "/Library/Application Support/Meant/Models/ggml-large-v3-turbo-q5_0.bin")
    static let vad = URL(fileURLWithPath: NSHomeDirectory() + "/Library/Application Support/Meant/Models/ggml-silero-v5.1.2.bin")
    static let giga = URL(fileURLWithPath: NSHomeDirectory() + "/Library/Application Support/Meant/Models/gigaam-v4-e2e-rnnt-Q8_0.gguf")
    static var gigaExists: Bool { FileManager.default.fileExists(atPath: giga.path) }
    static var whisperExists: Bool { FileManager.default.fileExists(atPath: whisper.path) }
}

@Suite("Whisper на синтезированной речи", .enabled(if: LocalModels.whisperExists))
struct WhisperIntegration {
    static let model = LocalModels.whisper
    static let vad = LocalModels.vad

    @Test func transcribesRussianWithTermsThroughSession() async throws {
        let audio = FileManager.default.temporaryDirectory.appending(path: "meant-test-\(UUID().uuidString).aiff")
        let say = Process()
        say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        say.arguments = ["-v", "Milena", "-o", audio.path, "Поправь опечатку в заголовке на главной странице."]
        try say.run()
        say.waitUntilExit()
        defer { try? FileManager.default.removeItem(at: audio) }

        let samples = try AudioFile.load(audio)
        let engine = WhisperEngine(modelURL: Self.model)
        let detector: any VoiceActivityDetecting = SileroVAD(modelURL: Self.vad) ?? EnergyVAD()
        let session = DictationSession(engine: engine, detector: detector, options: DictationOptions())
        for start in stride(from: 0, to: samples.count, by: 1_600) {
            await session.ingest(Array(samples[start..<min(samples.count, start + 1_600)]))
        }
        let transcript = try await session.finish()
        // Контекст Whisper обязан быть освобождён до выхода процесса, иначе ggml-metal падает в деструкторе.
        await engine.unload()
        #expect(transcript.language == "ru")
        #expect(transcript.text.lowercased().contains("опечатк"))
        #expect(transcript.text.lowercased().contains("заголов"))
    }

    @Test func silenceIsNothingHeard() async throws {
        let engine = WhisperEngine(modelURL: Self.model)
        let session = DictationSession(engine: engine, detector: EnergyVAD(), options: DictationOptions())
        await session.ingest(Array(repeating: 0, count: 16_000 * 2))
        await #expect(throws: SpeechError.nothingHeard) { try await session.finish() }
    }
}


/// Движок-заглушка: записывает, кого вызвали.
private actor StubEngine: SpeechEngine {
    let name: String
    let detected: String?
    private(set) var calls: [String?] = []
    private(set) var loaded = false

    init(_ name: String, detected: String? = nil) {
        self.name = name
        self.detected = detected
    }

    func load() { loaded = true }
    func unload() { loaded = false }
    func detectLanguage(_ samples: [Float], among candidates: [String]) -> String? { detected }
    func transcribe(_ samples: [Float], options: SpeechOptions) -> SpeechResult {
        calls.append(options.language)
        return SpeechResult(text: name, language: options.language, processingSeconds: 0.01)
    }
    nonisolated func abort() {}
}

@Suite("Выбор модели по языку")
struct RoutingTests {
    let audio = [Float](repeating: 0.1, count: 16_000)

    @Test(arguments: [("ru", "giga"), ("de", "whisper"), ("uk", "whisper"), ("en", "whisper")])
    func detectedLanguageChoosesEngine(_ language: String, _ expected: String) async throws {
        let engine = RoutedEngine(russian: StubEngine("giga"), general: StubEngine("whisper", detected: language))
        let result = try await engine.transcribe(audio, options: SpeechOptions())
        #expect(result.text == expected)
        #expect(result.language == language)
    }

    @Test func russianOnlySkipsLanguageDetection() async throws {
        // Whisper «слышит» английский, но человек сказал в настройках, что говорит только по-русски.
        let engine = RoutedEngine(russian: StubEngine("giga"), general: StubEngine("whisper", detected: "en"), candidateLanguages: ["ru"])
        let result = try await engine.transcribe(audio, options: SpeechOptions())
        #expect(result.text == "giga")
        #expect(result.language == "ru")
    }

    @Test func russianSpeechIsCheckedByBothModels() async throws {
        let engine = RoutedEngine(russian: StubEngine("Да, не трогай докер, они работают."),
                                  general: StubEngine("да не трогай вебхуки и докер они работают", detected: "ru"))
        #expect(try await engine.transcribe(audio, options: SpeechOptions()).text == "Да, не трогай вебхуки и докер, они работают.")
    }

    @Test func unknownLanguagePreviewIsNotForcedIntoCyrillic() async throws {
        let engine = RoutedEngine(russian: StubEngine("giga"), general: StubEngine("whisper"))
        #expect(try await engine.transcribe(audio, options: SpeechOptions(preview: true)).text == "whisper")
        #expect(try await engine.transcribe(audio, options: SpeechOptions(language: "ru", preview: true)).text == "giga")
    }
}

@Suite("GigaAM на синтезированной речи", .enabled(if: LocalModels.gigaExists))
struct GigaAMIntegration {
    @Test func transcribesRussianWithPunctuation() async throws {
        let audio = FileManager.default.temporaryDirectory.appending(path: "meant-giga-\(UUID().uuidString).aiff")
        let say = Process()
        say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        say.arguments = ["-v", "Milena", "-o", audio.path, "Поправь опечатку в заголовке. Экран профиля не трогай."]
        try say.run()
        say.waitUntilExit()
        defer { try? FileManager.default.removeItem(at: audio) }
        let engine = GigaAMEngine(modelURL: LocalModels.giga)
        let result = try await engine.transcribe(try AudioFile.load(audio), options: SpeechOptions(language: "ru"))
        await engine.unload()
        #expect(result.text.lowercased().contains("опечатк"))
        #expect(result.text.contains("не трогай"))
        #expect(result.text.contains("."))
    }
}

/// Silero-заглушка: голос только там, где громко.
private struct LoudIsVoice: VoiceActivityDetecting {
    mutating func reset() {}
    mutating func probabilities(for samples: [Float]) -> [Float] {
        stride(from: 0, to: samples.count, by: VoiceActivityFrame.size).map { start in
            AutomaticGain.rms(samples[start..<min(samples.count, start + VoiceActivityFrame.size)]) > 0.05 ? 1 : 0
        }
    }
}

@Suite("Шум после речи")
struct TrailingNoiseTests {
    private func tone(_ seconds: Double, _ level: Float) -> [Float] {
        (0..<Int(seconds * 16_000)).map { level * sin(Float($0) * 0.2) }
    }

    @Test func rustleAfterSpeechIsNotTranscribed() async throws {
        let engine = StubEngine("слово", detected: "ru")
        let session = DictationSession(engine: engine, detector: LoudIsVoice(), options: DictationOptions(language: "ru", livePreview: false))
        await session.ingest(tone(3, 0.4) + tone(4, 0.0001) + tone(1.5, 0.01) + tone(4, 0.0001))
        let transcript = try await session.finish()
        #expect(await engine.calls.count == 1, "шорох на 30 дБ тише речи не идёт в распознавание: \(transcript.segmentLog)")
    }

    @Test func quietSpeakerIsStillHeard() async throws {
        let engine = StubEngine("слово", detected: "ru")
        let session = DictationSession(engine: engine, detector: LoudIsVoice(), options: DictationOptions(language: "ru", livePreview: false))
        await session.ingest(tone(3, 0.02) + tone(4, 0.0001) + tone(3, 0.02) + tone(4, 0.0001))
        _ = try await session.finish()
        #expect(await engine.calls.count >= 1)
    }
}

/// Падает на первом куске, остальные распознаёт.
private actor FlakyEngine: SpeechEngine {
    private var count = 0
    func load() {}
    func unload() {}
    func detectLanguage(_ samples: [Float], among candidates: [String]) -> String? { "ru" }
    func transcribe(_ samples: [Float], options: SpeechOptions) throws -> SpeechResult {
        count += 1
        if count == 1 { throw SpeechError.transcriptionFailed(7) }
        return SpeechResult(text: "кусок \(count)", language: "ru", processingSeconds: 0.01)
    }
    nonisolated func abort() {}
}

@Suite("Сбой одного куска")
struct SegmentFailureTests {
    @Test func otherSegmentsSurvive() async throws {
        let speech = (0..<16_000 * 12).map { 0.3 * sin(Float($0) * 0.2) }
        let pause = [Float](repeating: 0, count: 16_000 * 2)
        let session = DictationSession(engine: FlakyEngine(), detector: LoudIsVoice(), options: DictationOptions(language: "ru", livePreview: false))
        await session.ingest(speech + pause + speech + pause)
        let transcript = try await session.finish()
        #expect(transcript.text.contains("кусок 2"))
        #expect(transcript.segmentLog.contains { $0.contains("failed") })
    }

    @Test func spellingServiceAnswersOrTimesOut() async {
        let started = ContinuousClock.now
        let unknown = await RussianDictionary.unknownWords(in: "ошибка випхуки docker")
        #expect(ContinuousClock.now - started < .seconds(2))
        #expect(!unknown.contains("ошибка"))
    }
}
