import Foundation
import MeantCore

public struct Transcript: Sendable, Equatable {
    public var text: String
    public var language: String?
    public var audioSeconds: Double
    /// Сколько пользователь ждал после остановки записи.
    public var tailSeconds: Double
    /// Суммарное время работы модели, включая распознавание во время записи.
    public var processingSeconds: Double
    public var segments: Int
    /// По куску на строку: границы в секундах, доля речи и сколько знаков вернул распознаватель. Без текста.
    public var segmentLog: [String] = []

    public init(text: String, language: String?, audioSeconds: Double, tailSeconds: Double,
                processingSeconds: Double, segments: Int) {
        self.text = text
        self.language = language
        self.audioSeconds = audioSeconds
        self.tailSeconds = tailSeconds
        self.processingSeconds = processingSeconds
        self.segments = segments
    }
}

/// Текст на экране во время диктовки: подтверждённая часть и уточняемый хвост.
public struct LiveText: Sendable, Equatable {
    public var confirmed: String
    public var tentative: String

    public init(confirmed: String = "", tentative: String = "") {
        self.confirmed = confirmed
        self.tentative = tentative
    }

    public var isEmpty: Bool { confirmed.isEmpty && tentative.isEmpty }
}

public struct DictationOptions: Sendable {
    public var language: String?
    public var candidateLanguages: [String]
    public var vocabulary: [String]
    /// Показывать текст по ходу речи.
    public var livePreview: Bool
    /// Язык для черновика, пока язык речи ещё не определён: обычно язык прошлой диктовки.
    /// На двух секундах звука автоопределение ошибается и пишет русскую речь по-английски.
    public var previewLanguage: String?

    public init(language: String? = nil, candidateLanguages: [String] = [], vocabulary: [String] = [], livePreview: Bool = true,
                previewLanguage: String? = nil) {
        self.language = language
        self.candidateLanguages = candidateLanguages
        self.vocabulary = vocabulary
        self.livePreview = livePreview
        self.previewLanguage = previewLanguage
    }
}

/// Одна диктовка: принимает звук, режет его по паузам и распознаёт куски ещё во время записи,
/// чтобы после остановки оставалось обработать только хвост.
public actor DictationSession {
    private let engine: any SpeechEngine
    private let options: DictationOptions
    private var detector: any VoiceActivityDetecting
    private var segmenter = PauseSegmenter()

    private var samples: [Float] = []
    /// Сколько сэмплов уже отброшено с начала записи.
    private var discarded = 0
    private var analysed = 0
    private var totalSamples = 0

    private var texts: [String] = []
    private var processing = 0.0
    private var lockedLanguage: String?
    /// Детектор по энергии рядом с Silero: тихую речь, которую Silero пропускает, он всё равно видит.
    private var energy = EnergyVAD()
    /// Усиление для детектора речи: тихий микрофон не должен выглядеть тишиной. Whisper получает исходный звук.
    private var gain = AutomaticGain()
    /// Громкость кадров VAD — чтобы отличать настоящую тишину от тихой речи.
    private var frameLevels: [Float] = []
    /// Кадры, где речь слышит Silero, а не только детектор по энергии.
    private var voiced: [Bool] = []
    /// Громкость самой громкой настоящей речи в этой диктовке.
    private var speechLevel: Float = 0
    private var chain: Task<Void, any Error>?
    private var segmentCount = 0
    private var segmentLog: [String] = []
    private var failure: (any Error)?
    private var firstLanguage: String?

    private nonisolated let liveContinuation: AsyncStream<LiveText>.Continuation
    /// Текст по ходу речи: подтверждённые куски и быстрый черновик ещё не законченного.
    public nonisolated let live: AsyncStream<LiveText>
    private var tentative = ""
    private var previewTask: Task<Void, Never>?
    /// Растёт при каждом новом куске: черновик старого куска уже не нужен.
    private var previewGeneration = 0
    private var lastPreviewSample = 0
    private var previewSeconds = 0.3
    /// Язык, определённый по первым секундам: переключает черновик, если человек сегодня говорит не на том языке, что вчера.
    private var probedLanguage: String?
    private var probed = false
    private var pendingFinals = 0
    private var previewEnabled: Bool

    public init(engine: any SpeechEngine, detector: sending any VoiceActivityDetecting, options: DictationOptions) {
        self.engine = engine
        self.detector = detector
        self.options = options
        self.lockedLanguage = options.language
        previewEnabled = options.livePreview
        (live, liveContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    public func ingest(_ chunk: [Float]) {
        samples.append(contentsOf: chunk)
        totalSamples += chunk.count
        analyse()
    }

    /// Дожидается всех кусков и возвращает итоговый текст.
    public func finish() async throws -> Transcript {
        let started = ContinuousClock.now
        previewEnabled = false
        await previewTask?.value
        defer { liveContinuation.finish() }

        // Дополняем последнее окно VAD тишиной, чтобы не потерять конец последнего слова.
        let remainder = totalSamples - analysed
        if remainder > 0 {
            let padding = VoiceActivityFrame.size - remainder % VoiceActivityFrame.size
            samples.append(contentsOf: repeatElement(0, count: padding % VoiceActivityFrame.size))
            totalSamples += padding % VoiceActivityFrame.size
            analyse()
        }
        if let tail = segmenter.finish() { enqueue(tail) }
        guard let chain else { throw SpeechError.nothingHeard }
        try await chain.value

        let text = TranscriptCleaner.join(texts)
        guard !text.isEmpty else { throw failure ?? SpeechError.nothingHeard }
        var transcript = Transcript(
            text: text,
            language: lockedLanguage ?? firstLanguage,
            audioSeconds: Double(totalSamples) / Double(SpeechFormat.sampleRate),
            tailSeconds: (ContinuousClock.now - started).seconds,
            processingSeconds: processing,
            segments: segmentCount
        )
        transcript.segmentLog = segmentLog
        liveContinuation.yield(LiveText(confirmed: text))
        return transcript
    }

    public func cancel() {
        previewEnabled = false
        previewTask?.cancel()
        chain?.cancel()
        engine.abort()
        liveContinuation.finish()
    }

    // MARK: - Нарезка

    private func analyse() {
        let available = (totalSamples - analysed) / VoiceActivityFrame.size * VoiceActivityFrame.size
        guard available > 0 else { return }
        let start = analysed - discarded
        let window = Array(samples[start..<start + available])
        analysed += available

        let boosted = gain.apply(window)
        var probabilities = detector.probabilities(for: boosted)
        let expected = available / VoiceActivityFrame.size
        // Детектор обязан вернуть по значению на окно; недостающее считаем речью, чтобы ничего не выбросить.
        if probabilities.count < expected {
            probabilities += repeatElement(1, count: expected - probabilities.count)
        }
        let energetic = energy.probabilities(for: window)
        var combined: [Float] = []
        for index in 0..<expected {
            let silero = probabilities[index]
            let loud = index < energetic.count ? energetic[index] : 0
            combined.append(max(silero, loud))
            voiced.append(silero >= 0.5)
            let frame = window[(index * VoiceActivityFrame.size)..<((index + 1) * VoiceActivityFrame.size)]
            frameLevels.append(AutomaticGain.rms(frame))
        }
        for cut in segmenter.append(combined) { enqueue(cut) }
        schedulePreview()
        discardConsumedSilence()
    }

    private func enqueue(_ cut: PauseSegmenter.Cut) {
        let seconds = { (frame: Int) in String(format: "%.1f", Double(frame) * VoiceActivityFrame.seconds) }
        let info = "\(seconds(cut.frames.lowerBound))–\(seconds(cut.frames.upperBound))s speech=\(seconds(cut.speechFrames))s"
        // Пропускаем только настоящую тишину: почти нет речи и громкость ниже −55 дБ.
        // Тихая речь, которую детектор не уверенно распознал, всё равно идёт в Whisper.
        let levels = frameLevels[max(0, min(cut.frames.lowerBound, frameLevels.count))..<min(cut.frames.upperBound, frameLevels.count)]
        let loudest = levels.max() ?? 0
        let silent = loudest < AutomaticGain.silenceLevel
        guard !(Double(cut.speechFrames) * VoiceActivityFrame.seconds < 0.1 && silent) else {
            segmentLog.append(info + " skipped-silence")
            return
        }
        // Шорох после речи: Silero голоса не слышит, и звук на 15 дБ тише уже сказанного. На таком модель сочиняет слова.
        // Тихого говорящего это не заденет: он сравнивается сам с собой.
        let range = max(0, min(cut.frames.lowerBound, voiced.count))..<min(cut.frames.upperBound, voiced.count)
        let voicedSeconds = Double(voiced[range].count { $0 }) * VoiceActivityFrame.seconds
        guard voicedSeconds >= 0.2 || speechLevel == 0 || loudest >= speechLevel * 0.18 else {
            segmentLog.append(info + " skipped-noise")
            return
        }
        if voicedSeconds >= 0.5 { speechLevel = max(speechLevel, loudest) }
        let audio = slice(frames: cut.frames)
        segmentCount += 1
        pendingFinals += 1
        previewGeneration += 1
        let previous = chain
        chain = Task { [weak self] in
            try await previous?.value
            try Task.checkCancellation()
            try await self?.transcribe(audio, info: info + String(format: " samples=%.1fs", Double(audio.count) / 16_000))
        }
    }

    private func transcribe(_ audio: [Float], info: String) async throws {
        // Проба по первым секундам совпала с языком прошлой диктовки — два независимых признака, определять в третий раз незачем.
        let agreed = probedLanguage != nil && probedLanguage == options.previewLanguage ? probedLanguage : nil
        let speechOptions = SpeechOptions(
            language: lockedLanguage ?? agreed,
            candidateLanguages: options.candidateLanguages,
            prompt: SpeechPrompt.make(vocabulary: options.vocabulary, previousText: texts.joined(separator: " "),
                                      language: lockedLanguage)
        )
        let result: SpeechResult
        do {
            result = try await engine.transcribe(audio, options: speechOptions)
        } catch {
            pendingFinals -= 1
            if error is CancellationError || error as? SpeechError == .cancelled { throw error }
            // Один неудачный кусок не должен стоить всей диктовки: остальные сохраняем, причину пишем в журнал.
            segmentLog.append(info + " failed: \(error)")
            failure = error
            return
        }
        pendingFinals -= 1
        processing += result.processingSeconds
        // Язык фиксируем по первому куску длиннее 4 секунд: короткая проба ошибается чаще.
        if lockedLanguage == nil, audio.count >= SpeechFormat.sampleRate * 4 { lockedLanguage = result.language }
        let cleaned = SpokenTerms.restore(in: TranscriptCleaner.clean(result.text), vocabulary: options.vocabulary)
        segmentLog.append(info + " raw=\(result.text.count) kept=\(cleaned.count) lang=\(result.language ?? "-")")
        guard !cleaned.isEmpty else { return }
        if firstLanguage == nil { firstLanguage = result.language }
        texts.append(cleaned)
        // Черновик этого куска теперь подтверждён; следующий черновик покажет то, что сказано после.
        if pendingFinals == 0 { tentative = "" }
        liveContinuation.yield(LiveText(confirmed: TranscriptCleaner.join(texts), tentative: tentative))
    }

    // MARK: - Черновик для экрана

    /// Быстрый черновик ещё не законченного куска, чтобы человек видел свои слова сразу.
    /// Не мешает окончательному распознаванию: запускается, только когда оно не занято.
    private func schedulePreview() {
        guard previewEnabled, previewTask == nil, pendingFinals == 0 else { return }
        guard Double(segmenter.pendingSpeechFrames) * VoiceActivityFrame.seconds >= 0.4 else { return }
        // Тишина после речи: шорох не показываем, иначе модель «слышит» в нём слова.
        let voicedNow = Double(voiced[min(segmenter.pendingStart, voiced.count)...].count { $0 }) * VoiceActivityFrame.seconds
        guard voicedNow >= 0.2 || speechLevel == 0 else { return }
        // Быстрая модель обновляет текст чаще, медленная — не занимает всё время черновиками.
        let interval = min(0.6, max(0.3, previewSeconds * 2))
        guard Double(totalSamples - lastPreviewSample) >= interval * Double(SpeechFormat.sampleRate) else { return }
        lastPreviewSample = totalSamples
        let audio = slice(frames: segmenter.pendingStart..<segmenter.frameCount)
        guard audio.count >= SpeechFormat.sampleRate / 2 else { return }
        let generation = previewGeneration
        let probe = !probed && lockedLanguage == nil && Double(audio.count) >= 3 * Double(SpeechFormat.sampleRate)
        if probe { probed = true }
        let candidates = options.candidateLanguages
        let previewOptions = SpeechOptions(
            language: lockedLanguage ?? probedLanguage ?? options.previewLanguage,
            candidateLanguages: options.candidateLanguages,
            prompt: SpeechPrompt.make(vocabulary: options.vocabulary, previousText: texts.joined(separator: " "), language: lockedLanguage),
            preview: true
        )
        let engine = engine
        // Отдельно от черновика: Whisper может ещё загружаться, а текст на экране ждать не должен.
        if probe {
            Task { [weak self] in
                if let language = await engine.detectLanguage(audio, among: candidates) { await self?.remember(language) }
            }
        }
        previewTask = Task { [weak self] in
            let result = try? await engine.transcribe(audio, options: previewOptions)
            await self?.previewFinished(result, generation: generation)
        }
    }

    private func remember(_ language: String) { probedLanguage = language }

    private func previewFinished(_ result: SpeechResult?, generation: Int) {
        previewTask = nil
        if let result { previewSeconds = result.processingSeconds }
        guard previewEnabled, generation == previewGeneration, let text = result?.text else { return }
        tentative = SpokenTerms.restore(in: TranscriptCleaner.cleanPreview(text), vocabulary: options.vocabulary)
        liveContinuation.yield(LiveText(confirmed: TranscriptCleaner.join(texts), tentative: tentative))
    }

    private func slice(frames: Range<Int>) -> [Float] {
        let lower = max(0, frames.lowerBound * VoiceActivityFrame.size - discarded)
        let upper = min(samples.count, frames.upperBound * VoiceActivityFrame.size - discarded)
        return lower < upper ? Array(samples[lower..<upper]) : []
    }

    /// Освобождает звук, который уже ушёл в распознавание: длинная диктовка не должна занимать память.
    private func discardConsumedSilence() {
        let consumed = segmenter.pendingStart * VoiceActivityFrame.size - discarded
        guard consumed > SpeechFormat.sampleRate * 5 else { return }
        samples.removeFirst(consumed)
        discarded += consumed
    }
}

/// Подсказка для Whisper: сначала термины, затем хвост уже распознанного текста.
public enum SpeechPrompt {
    static let vocabularyLimit = 320
    static let contextLimit = 220

    /// Образец дословной речи: Whisper подражает стилю подсказки и тогда не выбрасывает «нет, подожди»,
    /// а без неё «причёсывает» речь и теряет самоисправления.
    static let verbatimSeeds: [String: String] = [
        "ru": "Так, э-э, значит, в API и README: три, нет, подожди, пять.",
        "en": "So, um, three, no, wait, five.",
        "uk": "Так, е-е, значить, в API і README: три, ні, стривай, п'ять.",
        "de": "Also, äh, drei, nein, warte, fünf.",
        "es": "Bueno, eh, tres, no, espera, cinco.",
        "fr": "Alors, euh, trois, non, attends, cinq.",
        "pl": "No, yyy, trzy, nie, czekaj, pięć.",
    ]

    public static func make(vocabulary: [String], previousText: String, language: String?) -> String {
        var terms = ""
        for term in vocabulary {
            let next = terms.isEmpty ? term : terms + ", " + term
            if next.count > vocabularyLimit { break }
            terms = next
        }
        var parts: [String] = []
        if !terms.isEmpty { parts.append(terms + ".") }
        if previousText.isEmpty, ProcessInfo.processInfo.environment["MEANT_NO_SEED"] == nil,
           let language, let seed = verbatimSeeds[String(language.prefix(2))] {
            parts.append(seed)
        }
        if !previousText.isEmpty {
            var tail = String(previousText.suffix(contextLimit))
            if tail.count == contextLimit, let space = tail.firstIndex(of: " ") { tail = String(tail[space...]) }
            parts.append(tail.trimmingCharacters(in: .whitespaces))
        }
        return parts.joined(separator: " ")
    }
}
