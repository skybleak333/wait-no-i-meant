import Foundation
import MeantCore
import MeantSpeech

/// Владеет тяжёлыми частями: моделью распознавания и языковой моделью. Грузит заранее, выгружает в простое.
final class EngineHost {
    static let shared = EngineHost()

    private let store = ModelStore.shared
    private let settings = AppSettings.shared
    private var speech: (any SpeechEngine)?
    private var speechKey: String?
    private var server: LlamaServer?
    private var serverModelID: String?
    private var rewriter: Rewriter?
    private var rewriterKey: String?
    private var idleTask: Task<Void, Never>?

    private init() {}

    /// Достаточно одной модели: без GigaAM русский распознаёт Whisper, без Whisper остаются русский и английский.
    var speechReady: Bool { ModelCatalog.speech.contains(where: store.isReady) }
    var languageModelReady: Bool {
        settings.provider != .local || store.isReady(ModelCatalog.languageModel(id: settings.localModelID))
    }

    func speechEngine() throws -> any SpeechEngine {
        let hasRussian = settings.useGigaAM && store.isReady(ModelCatalog.gigaAM)
        let hasGeneral = store.isReady(ModelCatalog.whisperTurbo)
        let languages = settings.speechLanguage.map { [$0] } ?? settings.candidateLanguages
        let key = "\(hasRussian)|\(hasGeneral)|\(languages.joined(separator: ","))"
        if let speech, speechKey == key { return speech }
        let old = speech
        Task { await old?.unload() }
        let engine: any SpeechEngine
        switch (hasRussian, hasGeneral) {
        case (true, true):
            engine = RoutedEngine(russian: GigaAMEngine(modelURL: store.url(for: ModelCatalog.gigaAM)),
                                  general: WhisperEngine(modelURL: store.url(for: ModelCatalog.whisperTurbo)), candidateLanguages: languages)
        case (false, true): engine = WhisperEngine(modelURL: store.url(for: ModelCatalog.whisperTurbo))
        case (true, false): engine = GigaAMEngine(modelURL: store.url(for: ModelCatalog.gigaAM))
        case (false, false): throw SpeechError.modelMissing(ModelCatalog.gigaAM.fileName)
        }
        speech = engine
        speechKey = key
        return engine
    }

    var vadURL: URL? { store.isReady(ModelCatalog.sileroVAD) ? store.url(for: ModelCatalog.sileroVAD) : nil }

    /// Новый детектор на каждую диктовку: у Silero своё состояние, делить его нельзя.
    nonisolated static func makeDetector(vadURL: URL?) -> sending any VoiceActivityDetecting {
        if let vadURL, let silero = SileroVAD(modelURL: vadURL) { return silero }
        return EnergyVAD()
    }

    /// Переписчик под текущие настройки. Пересоздаётся, если поменялись модель или сервис.
    func currentRewriter() throws -> Rewriter {
        let key = "\(settings.provider.rawValue)|\(settings.localModelID)|\(settings.remoteBaseURL)|\(settings.remoteModel)|\(settings.anthropicModel)"
        if let rewriter, rewriterKey == key { return rewriter }
        let model: any LanguageModel
        switch settings.provider {
        case .local:
            let spec = ModelCatalog.languageModel(id: settings.localModelID)
            guard store.isReady(spec) else { throw LanguageModelError.modelMissing }
            if serverModelID != spec.id {
                let old = server
                Task { await old?.stop() }
                var configuration = LlamaServer.Configuration(executable: Self.serverExecutable, model: store.url(for: spec))
                // Qwen3.5 с копированием n-грамм медленнее: её состояние нельзя дёшево откатить (замер — docs/TESTING.md).
                configuration.speculativeNgrams = spec.id != ModelCatalog.qwen35.id
                configuration.idleSleepSeconds = max(60, settings.idleUnloadMinutes * 60)
                configuration.logFile = URL.applicationSupportDirectory.appending(path: "Meant/Logs/llama-server.log")
                configuration.pidFile = URL.applicationSupportDirectory.appending(path: "Meant/llama-server.pid")
                server = LlamaServer(configuration: configuration)
                serverModelID = spec.id
            }
            model = server!.client(name: spec.title)
        case .openAICompatible:
            guard let url = URL(string: settings.remoteBaseURL), !settings.remoteModel.isEmpty else { throw LanguageModelError.notConfigured }
            model = OpenAICompatibleClient(name: settings.remoteModel, baseURL: url, apiKey: Keychain.read("openai-compatible"),
                                           model: settings.remoteModel)
        case .anthropic:
            guard let key = Keychain.read("anthropic"), !key.isEmpty else { throw LanguageModelError.notConfigured }
            model = AnthropicClient(apiKey: key, model: settings.anthropicModel)
        }
        let rewriter = Rewriter(model: model, unknownWords: RussianDictionary.unknownWords)
        self.rewriter = rewriter
        rewriterKey = key
        return rewriter
    }

    /// Пока человек говорит, поднимаем обе модели: к концу фразы они уже в памяти.
    func prewarm(mode: TargetMode = .universal) {
        idleTask?.cancel()
        if let engine = try? speechEngine() { Task { try? await engine.load() } }
        guard settings.rewriteEnabled, let rewriter = try? currentRewriter() else { return }
        let language = settings.outputLanguage
        let local = settings.provider == .local
        Task {
            try? await rewriter.prepare()
            // Прогреваем кэш только у своей модели: у облачных сервисов это лишний платный запрос.
            if local { await rewriter.warmUp(mode: mode, outputLanguage: language) }
        }
    }

    /// Распознавание выгружается после простоя; языковую модель выгружает сам сервер (`--sleep-idle-seconds`).
    func scheduleIdleUnload() {
        idleTask?.cancel()
        let minutes = settings.idleUnloadMinutes
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(minutes * 60))
            guard !Task.isCancelled else { return }
            await self?.speech?.unload()
        }
    }

    /// Освобождение перед выходом: контексты распознавания нужно закрыть до завершения процесса.
    func shutdown() async {
        idleTask?.cancel()
        await speech?.unload()
        await server?.stop()
    }

    static var serverExecutable: URL {
        Bundle.main.bundleURL.appending(path: "Contents/Helpers/llama-server/llama-server")
    }
}
