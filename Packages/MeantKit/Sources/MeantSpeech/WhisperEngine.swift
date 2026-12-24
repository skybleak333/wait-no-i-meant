import Foundation
import Synchronization
import whisper

/// Обёртка над whisper.cpp. Все вызовы C API идут через одну последовательную очередь:
/// контекст Whisper не потокобезопасен, а `whisper_full` надолго блокирует поток.
public actor WhisperEngine: SpeechEngine {
    private nonisolated let queue = DispatchSerialQueue(label: "app.meant.whisper", qos: .userInitiated)
    public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private let modelURL: URL
    private nonisolated let abortFlag = AbortFlag()
    private var context: OpaquePointer?
    /// Отдельное состояние для черновиков: укороченное окно не должно попадать в основное состояние,
    /// иначе следующее определение языка идёт по обрезанному окну и ошибается.
    private var previewState: OpaquePointer?

    public init(modelURL: URL) {
        self.modelURL = modelURL
        whisper_log_set({ _, _, _ in }, nil)
    }

    isolated deinit {
        if let previewState { whisper_free_state(previewState) }
        if let context { whisper_free(context) }
    }

    public var isLoaded: Bool { context != nil }

    public func load() throws {
        guard context == nil else { return }
        guard FileManager.default.fileExists(atPath: modelURL.path) else {
            throw SpeechError.modelMissing(modelURL.lastPathComponent)
        }
        var params = whisper_context_default_params()
        params.use_gpu = true
        params.flash_attn = true
        guard let loaded = whisper_init_from_file_with_params(modelURL.path, params) else {
            throw SpeechError.modelFailedToLoad
        }
        context = loaded
        warmUp(loaded)
    }

    /// Первый вызов Whisper собирает конвейеры Metal и идёт вдвое дольше. Делаем его на секунде тишины сразу
    /// после загрузки — модель грузится, пока человек говорит, и первая настоящая фраза распознаётся без задержки.
    private func warmUp(_ context: OpaquePointer) {
        var params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        params.n_threads = Self.threads
        params.print_progress = false
        params.print_realtime = false
        params.no_context = true
        params.single_segment = true
        params.max_tokens = 1
        let silence = [Float](repeating: 0, count: SpeechFormat.sampleRate)
        "en".withCString { language in
            params.language = language
            _ = whisper_full(context, params, silence, Int32(silence.count))
        }
    }

    public func unload() {
        if let previewState { whisper_free_state(previewState) }
        previewState = nil
        if let context { whisper_free(context) }
        context = nil
    }

    public nonisolated func abort() { abortFlag.raise() }

    public func detectLanguage(_ samples: [Float], among candidates: [String]) -> String? {
        guard let context, !samples.isEmpty else { return nil }
        let threads = Self.threads
        guard whisper_pcm_to_mel(context, samples, Int32(samples.count), threads) == 0 else { return nil }
        var probabilities = [Float](repeating: 0, count: Int(whisper_lang_max_id()) + 1)
        let best = whisper_lang_auto_detect(context, 0, threads, &probabilities)
        guard best >= 0 else { return nil }
        return Self.pickLanguage(probabilities: probabilities, best: Int(best), candidates: candidates)
    }

    public func transcribe(_ samples: [Float], options: SpeechOptions) throws -> SpeechResult {
        try load()
        guard let context else { throw SpeechError.modelFailedToLoad }
        abortFlag.lower()

        let started = ContinuousClock.now
        // Whisper требует хотя бы секунду звука, иначе возвращает пустой результат.
        var audio = samples
        let minimum = SpeechFormat.sampleRate + SpeechFormat.sampleRate / 10
        if audio.count < minimum { audio.append(contentsOf: repeatElement(0, count: minimum - audio.count)) }

        // Черновику не нужен отдельный проход определения языка: Whisper определит его сам внутри распознавания.
        let language = options.language
            ?? (options.preview ? nil : detectLanguage(audio, among: options.candidateLanguages)) ?? "auto"

        var params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        params.n_threads = Self.threads
        params.print_progress = false
        params.print_realtime = false
        params.print_timestamps = false
        params.print_special = false
        params.translate = false
        params.no_context = true
        params.no_timestamps = true
        params.suppress_blank = true
        params.suppress_nst = true
        params.temperature = 0
        params.temperature_inc = 0.2
        params.greedy.best_of = 1
        if options.preview {
            // Кодировщик обрабатывает только реальную длину звука (50 позиций на секунду) вместо полных 30 с:
            // черновик на 5 секунд речи получается в несколько раз быстрее. Качество чуть ниже, поэтому только для экрана.
            let seconds = Double(audio.count) / Double(SpeechFormat.sampleRate)
            params.audio_ctx = Int32(min(1500, Int(seconds * 50) + 96))
            params.temperature_inc = 0
            params.single_segment = true
        }
        params.abort_callback = { pointer in
            guard let pointer else { return false }
            return Unmanaged<AbortFlag>.fromOpaque(pointer).takeUnretainedValue().isRaised
        }
        params.abort_callback_user_data = Unmanaged.passUnretained(abortFlag).toOpaque()

        if options.preview, previewState == nil { previewState = whisper_init_state(context) }
        let state = options.preview ? previewState : nil
        let status = language.withCString { languagePointer in
            options.prompt.withCString { promptPointer in
                params.language = languagePointer
                params.initial_prompt = options.prompt.isEmpty ? nil : promptPointer
                if let state { return whisper_full_with_state(context, state, params, audio, Int32(audio.count)) }
                return whisper_full(context, params, audio, Int32(audio.count))
            }
        }
        if abortFlag.isRaised { throw SpeechError.cancelled }
        guard status == 0 else { throw SpeechError.transcriptionFailed(status) }

        var text = ""
        let count = state.map { whisper_full_n_segments_from_state($0) } ?? whisper_full_n_segments(context)
        for index in 0..<count {
            let pointer = state.map { whisper_full_get_segment_text_from_state($0, index) } ?? whisper_full_get_segment_text(context, index)
            if let pointer { text += String(cString: pointer) }
        }
        let languageID = state.map { whisper_full_lang_id_from_state($0) } ?? whisper_full_lang_id(context)
        let detected = whisper_lang_str(languageID).map { String(cString: $0) }
        let elapsed = ContinuousClock.now - started
        return SpeechResult(
            text: text.trimmingCharacters(in: .whitespacesAndNewlines),
            language: detected,
            processingSeconds: elapsed.seconds
        )
    }

    static func pickLanguage(probabilities: [Float], best: Int, candidates: [String]) -> String? {
        let allowed = candidates.compactMap { code -> Int? in
            let id = Int(whisper_lang_id(code))
            return probabilities.indices.contains(id) ? id : nil
        }
        let chosen = allowed.max { probabilities[$0] < probabilities[$1] } ?? best
        return whisper_lang_str(Int32(chosen)).map { String(cString: $0) }
    }

    private static let threads = Int32(max(2, min(6, ProcessInfo.processInfo.activeProcessorCount - 4)))
}

/// Флаг отмены, который читает C-колбэк из потоков ggml.
final class AbortFlag: Sendable {
    private let value = Atomic<Bool>(false)
    var isRaised: Bool { value.load(ordering: .relaxed) }
    func raise() { value.store(true, ordering: .relaxed) }
    func lower() { value.store(false, ordering: .relaxed) }
}

