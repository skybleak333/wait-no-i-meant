import CTranscribe
import Foundation

/// GigaAM-v4 через transcribe.cpp: русская речь с английскими вкраплениями.
///
/// На живой речи точнее Whisper turbo, сам ставит знаки, не «причёсывает» оговорки и работает в десятки раз быстрее
/// (замеры — docs/TESTING.md). Подсказку терминов не принимает: их возвращает `SpokenTerms`.
public actor GigaAMEngine: SpeechEngine {
    private nonisolated let queue = DispatchSerialQueue(label: "app.meant.gigaam", qos: .userInitiated)
    public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private let modelURL: URL
    private nonisolated let abortFlag = AbortFlag()
    private var session: OpaquePointer?

    public init(modelURL: URL) {
        self.modelURL = modelURL
        transcribe_log_set({ _, _, _ in }, nil)
    }

    isolated deinit {
        if let session { transcribe_close(session) }
    }

    public func load() throws {
        guard session == nil else { return }
        guard FileManager.default.fileExists(atPath: modelURL.path) else {
            throw SpeechError.modelMissing(modelURL.lastPathComponent)
        }
        _ = transcribe_init_backends_default()
        var modelParams = transcribe_model_load_params()
        transcribe_model_load_params_init(&modelParams)
        var sessionParams = transcribe_session_params()
        transcribe_session_params_init(&sessionParams)
        var opened: OpaquePointer?
        guard transcribe_open(modelURL.path, &modelParams, &sessionParams, &opened) == TRANSCRIBE_OK, let opened else {
            throw SpeechError.modelFailedToLoad
        }
        transcribe_set_abort_callback(opened, { pointer in
            guard let pointer else { return false }
            return Unmanaged<AbortFlag>.fromOpaque(pointer).takeUnretainedValue().isRaised
        }, Unmanaged.passUnretained(abortFlag).toOpaque())
        session = opened
        // Первый запуск собирает конвейеры Metal: делаем его, пока человек ещё говорит.
        _ = try? run([Float](repeating: 0, count: SpeechFormat.sampleRate))
    }

    public func unload() {
        if let session { transcribe_close(session) }
        session = nil
    }

    public nonisolated func abort() { abortFlag.raise() }

    /// Модель знает только русский и английский и сама язык не сообщает.
    public func detectLanguage(_ samples: [Float], among candidates: [String]) -> String? { nil }

    public func transcribe(_ samples: [Float], options: SpeechOptions) throws -> SpeechResult {
        try load()
        abortFlag.lower()
        let started = ContinuousClock.now
        var audio = samples
        if audio.count < SpeechFormat.sampleRate / 2 {
            audio.append(contentsOf: repeatElement(0, count: SpeechFormat.sampleRate / 2 - audio.count))
        }
        let text = try run(audio)
        return SpeechResult(text: text.trimmingCharacters(in: .whitespacesAndNewlines), language: "ru",
                            processingSeconds: (ContinuousClock.now - started).seconds)
    }

    private func run(_ audio: [Float]) throws -> String {
        guard let session else { throw SpeechError.modelFailedToLoad }
        var params = transcribe_run_params()
        transcribe_run_params_init(&params)
        let status = transcribe_run(session, audio, Int32(audio.count), &params)
        if abortFlag.isRaised { throw SpeechError.cancelled }
        guard status == TRANSCRIBE_OK else { throw SpeechError.transcriptionFailed(Int32(bitPattern: status.rawValue)) }
        return transcribe_full_text(session).map { String(cString: $0) } ?? ""
    }
}
