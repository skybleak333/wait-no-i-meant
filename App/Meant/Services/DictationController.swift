import AppKit
import MeantCore
import MeantSpeech
import Observation

enum Stage: Equatable {
    case transcribing, composing, checking, repairing, shortening

    var title: String {
        switch self {
        case .transcribing: "Распознаю речь"
        case .composing: "Формулирую задачу"
        case .checking: "Сверяю с речью"
        case .repairing: "Исправляю неточности"
        case .shortening: "Укладываю в лимит"
        }
    }
}

enum Phase: Equatable {
    case idle
    case listening
    case processing(Stage)
    /// Задача готова и ждёт в панели: можно поправить и вставить.
    case review
    case finished(String)
    case failed(String)

    var isBusy: Bool {
        switch self {
        case .listening, .processing: true
        default: false
        }
    }
}

/// Результат одной диктовки или обработки выделения: всё, что нужно предпросмотру.
struct WorkResult: Equatable, Identifiable {
    var id = UUID()
    var source: String
    var sourceKind: SourceKind
    var transcript: Transcript?
    var rewrite: RewriteResult?
    var mode: TargetMode
    var text: String
    var appName: String
    var startedProcessing: Date
    /// Расшифровку поправили после того, как собрали задачу: задачу стоит пересобрать.
    var sourceEdited = false

    var needsAttention: Bool {
        guard let rewrite else { return false }
        return rewrite.draft.question != nil || rewrite.overLimit || !rewrite.report.missing.isEmpty || !rewrite.report.invented.isEmpty
    }
}

/// Весь путь от нажатия клавиши до текста в чужом поле ввода.
@Observable
final class DictationController {
    static let shared = DictationController()

    private(set) var phase: Phase = .idle
    private(set) var mode: TargetMode = .universal
    private(set) var modeReason = ""
    private(set) var targetAppName = ""
    private(set) var listeningSince: Date?
    /// Текст по ходу речи для панели.
    private(set) var live = LiveText()
    private(set) var targetBundleID: String?
    /// Яркость свечения панели: громкость, сглаженная во времени.
    private(set) var glowLevel: Float = 0
    private(set) var liveDraft = ""
    private(set) var current: WorkResult?
    private(set) var recoverableSeconds: Double?
    /// Громкость для волны в HUD: обновляется 30 раз в секунду, только пока идёт запись.
    private(set) var levelSnapshot: [Float] = Array(repeating: 0, count: LevelMeter.capacity)
    let levels = LevelMeter()
    @ObservationIgnored private var meterTask: Task<Void, Never>?

    @ObservationIgnored private let settings = AppSettings.shared
    @ObservationIgnored private let engines = EngineHost.shared
    @ObservationIgnored private let capture = AudioCapture()
    @ObservationIgnored private var session: DictationSession?
    @ObservationIgnored private var feeder: Task<Void, Never>?
    @ObservationIgnored private var chunks: AsyncStream<[Float]>.Continuation?
    @ObservationIgnored private var journal: RecordingJournal?
    @ObservationIgnored private var focus: FocusSnapshot?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var resetTask: Task<Void, Never>?
    @ObservationIgnored private var maxLengthTask: Task<Void, Never>?

    /// Звук пишется сюда с первой секунды и удаляется только после успешной обработки.
    static let journalURL = URL.applicationSupportDirectory.appending(path: "Meant/Recovery/last-dictation.pcm")
    static let maxRecording: Duration = .seconds(20 * 60)

    private init() {
        checkRecovery()
    }

    // MARK: - Запись

    func toggle() {
        switch phase {
        case .listening: stop()
        case .processing: break
        default: start()
        }
    }

    func start() {
        guard !phase.isBusy else { return }
        resetTask?.cancel()
        let snapshot = FocusSnapshot.capture(settings: settings)
        focus = snapshot
        targetAppName = snapshot.appName
        (mode, modeReason) = settings.autoDetectMode ? (snapshot.detectedMode, snapshot.reason) : (settings.manualMode, "выбран вручную")
        guard engines.speechReady else {
            fail("Модель распознавания ещё не скачана. Откройте «Модели» в настройках.")
            AppDelegate.shared?.showOnboarding()
            return
        }
        live = LiveText()
        liveDraft = ""
        current = nil
        targetBundleID = snapshot.bundleID
        levels.reset()
        phase = .listening
        listeningSince = .now
        EventLog.write("start mode=\(mode.rawValue) reason=\(modeReason) app=\(snapshot.bundleID ?? "-")")
        startMeter()
        PanelController.shared.show()
        engines.prewarm(mode: mode)
        Sounds.start()
        HotkeyCenter.shared.register(.escape, id: HotkeyID.cancel) { [weak self] phase in
            if phase == .pressed { self?.cancel() }
        }

        work = Task { [weak self] in
            guard let self else { return }
            guard await AudioCapture.requestAccess() else {
                self.fail("Нет доступа к микрофону. Разрешите его в Системных настройках → Конфиденциальность → Микрофон.")
                return
            }
            do {
                let engine = try self.engines.speechEngine()
                let session = DictationSession(engine: engine, detector: EngineHost.makeDetector(vadURL: self.engines.vadURL), options: self.dictationOptions)
                self.session = session
                let (stream, continuation) = AsyncStream<[Float]>.makeStream(bufferingPolicy: .unbounded)
                self.chunks = continuation
                self.feeder = Task { for await chunk in stream { await session.ingest(chunk) } }
                Task { [weak self] in
                    for await text in session.live { self?.live = text }
                }
                try? FileManager.default.removeItem(at: Self.journalURL)
                let journal = try? RecordingJournal(url: Self.journalURL)
                self.journal = journal
                let levels = self.levels
                try await self.capture.start(deviceID: self.settings.inputDeviceID) { samples, level in
                    continuation.yield(samples)
                    journal?.append(samples)
                    levels.push(level)
                }
                self.maxLengthTask = Task { [weak self] in
                    try? await Task.sleep(for: Self.maxRecording)
                    if !Task.isCancelled, self?.phase == .listening { self?.stop() }
                }
            } catch {
                await self.capture.stop()
                self.fail(error.localizedDescription)
            }
        }
    }

    func stop() {
        guard phase == .listening else { return }
        EventLog.write("stop")
        maxLengthTask?.cancel()
        Sounds.stop()
        phase = .processing(.transcribing)
        let started = Date.now
        let previous = work
        work = Task { [weak self] in
            guard let self else { return }
            await previous?.value
            await self.capture.stop()
            self.chunks?.finish()
            await self.feeder?.value
            self.journal?.close()
            guard let session = self.session else { return self.fail("Запись не началась") }
            do {
                let transcript = try await session.finish()
                EventLog.write(String(format: "transcribed audio=%.1fs tail=%.2fs compute=%.2fs segments=%d lang=%@ chars=%d",
                                      transcript.audioSeconds, transcript.tailSeconds, transcript.processingSeconds,
                                      transcript.segments, transcript.language ?? "-", transcript.text.count))
                for line in transcript.segmentLog { EventLog.write("  segment \(line)") }
                try Task.checkCancellation()
                try await self.process(source: transcript.text, kind: .speech, transcript: transcript, started: started)
                self.journal?.discard()
                self.journal = nil
            } catch is CancellationError {
            } catch SpeechError.nothingHeard {
                self.journal?.discard()
                self.fail("Не расслышал ни слова. Проверьте микрофон в настройках.")
            } catch {
                self.fail(error.localizedDescription)
            }
        }
    }

    func cancel() {
        EventLog.write("cancelled phase=\(phase)")
        if phase == .review || !phase.isBusy {
            finish(.idle)
            return
        }
        maxLengthTask?.cancel()
        work?.cancel()
        Task {
            await capture.stop()
            await session?.cancel()
        }
        chunks?.finish()
        journal?.discard()
        journal = nil
        finish(.idle)
    }

    /// Обработка выделенного текста: исходник заменяется результатом.
    func processSelection() {
        guard !phase.isBusy else { return }
        resetTask?.cancel()
        let snapshot = FocusSnapshot.capture(settings: settings)
        focus = snapshot
        targetAppName = snapshot.appName
        (mode, modeReason) = settings.autoDetectMode ? (snapshot.detectedMode, snapshot.reason) : (settings.manualMode, "выбран вручную")
        liveDraft = ""
        live = LiveText()
        targetBundleID = snapshot.bundleID
        phase = .processing(.composing)
        engines.prewarm()
        HotkeyCenter.shared.register(.escape, id: HotkeyID.cancel) { [weak self] phase in
            if phase == .pressed { self?.cancel() }
        }
        let started = Date.now
        work = Task { [weak self] in
            guard let self else { return }
            // Панель показываем после копирования: она забирает клавиатуру, и ⌘C ушло бы в неё, а не в приложение.
            let selection = await PasteService.copySelection()
            PanelController.shared.show()
            guard let text = selection else {
                return self.fail("Выделите текст, который нужно превратить в задачу")
            }
            do {
                try await self.process(source: text, kind: .text, transcript: nil, started: started)
            } catch is CancellationError {
            } catch {
                self.fail(error.localizedDescription)
            }
        }
    }

    // MARK: - Обработка

    private var dictationOptions: DictationOptions {
        DictationOptions(language: settings.speechLanguage, candidateLanguages: settings.candidateLanguages,
                         vocabulary: settings.vocabulary, livePreview: true,
                         previewLanguage: settings.speechLanguage ?? settings.lastSpeechLanguage ?? settings.candidateLanguages.first ?? "ru")
    }

    private func process(source: String, kind: SourceKind, transcript: Transcript?, started: Date,
                         forcePreview: Bool = false) async throws {
        if let language = transcript?.language { settings.lastSpeechLanguage = language }
        var result = WorkResult(source: source, sourceKind: kind, transcript: transcript, rewrite: nil, mode: mode,
                                text: source, appName: targetAppName, startedProcessing: started)
        // Расшифровка сразу видна в панели, задача собирается под ней.
        current = result
        if settings.rewriteEnabled {
            phase = .processing(.composing)
            let rewriter = try engines.currentRewriter()
            let request = RewriteRequest(source: source, kind: kind, mode: mode, outputLanguage: settings.outputLanguage,
                                         sourceLanguage: transcript?.language, vocabulary: settings.vocabulary)
            let rewrite = try await rewriter.rewrite(request) { [weak self] progress in
                Task { @MainActor in self?.apply(progress) }
            }
            try Task.checkCancellation()
            EventLog.write(String(format: "rewritten total=%.2fs first=%.2fs attempts=%d tokens=%d chars=%d missing=%d invented=%d verbatim=%d",
                                  rewrite.totalSeconds, rewrite.firstTokenSeconds, rewrite.attempts, rewrite.outputTokens,
                                  rewrite.characterCount, rewrite.report.missing.count, rewrite.report.invented.count,
                                  rewrite.draft.verbatim.count))
            result.rewrite = rewrite
            result.text = rewrite.text
            // Если человек успел поправить расшифровку, пока собиралась задача, его правка важнее.
            if let edited = current, edited.sourceEdited { result.source = edited.source; result.sourceEdited = true }
        } else if let prefix = mode.commandPrefix {
            result.text = prefix + source
        }
        current = result
        engines.scheduleIdleUnload()
        HistoryStore.shared.add(HistoryItem(source: source, sourceKind: kind, result: result.text, mode: mode,
                                            appName: targetAppName, seconds: Date.now.timeIntervalSince(started)))
        let review = forcePreview || settings.afterDictation == .review || result.needsAttention
        if review {
            EventLog.write("review attention=\(result.needsAttention)")
            phase = .review
            HotkeyCenter.shared.unregister(id: HotkeyID.cancel)
        } else {
            await insert(result.text)
        }
    }

    private func apply(_ progress: RewriteProgress) {
        guard case .processing = phase else { return }
        switch progress {
        case .draft(let draft): liveDraft = draft.task
        case .checking: phase = .processing(.checking)
        case .repairing: phase = .processing(.repairing)
        case .shortening: phase = .processing(.shortening)
        }
    }

    /// Вставка в то приложение, где было нажато сочетание.
    func insert(_ text: String) async {
        let elapsed = current.map { Date.now.timeIntervalSince($0.startedProcessing) } ?? 0
        // Панель не забирала фокус у приложения: после её закрытия ключевым снова становится поле человека.
        PanelController.shared.close(animated: false)
        try? await Task.sleep(for: .milliseconds(90))
        let outcome = await PasteService.paste(text, into: focus?.application, mode: current?.mode ?? mode)
        EventLog.write(String(format: "inserted outcome=%@ since-stop=%.2fs chars=%d", "\(outcome)", elapsed, text.count))
        switch outcome {
        case .pasted:
            finish(.finished(String(format: "Вставлено · %.1f с", elapsed)))
        case .copiedOnly(let reason):
            finish(.finished(reason))
        }
    }

    // MARK: - Предпросмотр

    func updateText(_ text: String) { current?.text = text }

    /// Другой режим: тот же разбор, другой формат. Модель второй раз не нужна.
    func rerender(as newMode: TargetMode) {
        guard var result = current else { return }
        result.mode = newMode
        if let rewrite = result.rewrite {
            result.text = TaskRenderer.render(rewrite.draft, for: newMode, language: rewrite.language)
        } else {
            result.text = (newMode.commandPrefix ?? "") + result.source
        }
        current = result
        mode = newMode
    }

    func showSource() {
        guard var result = current else { return }
        result.text = (result.mode.commandPrefix ?? "") + result.source
        current = result
    }

    func regenerate(answer: String? = nil) {
        guard let result = current, !phase.isBusy else { return }
        phase = .processing(.composing)
        liveDraft = ""
        let started = Date.now
        work = Task { [weak self] in
            guard let self else { return }
            do {
                let rewriter = try self.engines.currentRewriter()
                let request = RewriteRequest(source: result.source, kind: result.sourceKind, mode: result.mode,
                                             outputLanguage: self.settings.outputLanguage, sourceLanguage: result.transcript?.language,
                                             vocabulary: self.settings.vocabulary, clarification: answer)
                let rewrite = try await rewriter.rewrite(request)
                EventLog.write(String(format: "regenerated total=%.2fs answer=%@ chars=%d", rewrite.totalSeconds,
                                      answer == nil ? "no" : "yes", rewrite.characterCount))
                var updated = result
                updated.id = UUID()
                updated.rewrite = rewrite
                updated.text = rewrite.text
                updated.startedProcessing = started
                updated.sourceEdited = false
                self.current = updated
                self.phase = .review
            } catch {
                self.fail(error.localizedDescription)
            }
        }
    }

    func insertTask() {
        guard phase == .review, let text = current?.text, !text.isEmpty else { return }
        Task { await insert(text) }
    }

    /// Расшифровка без обработки. Для /goal команда остаётся в начале.
    func insertSource() {
        guard let result = current else { return }
        Task { await insert((result.mode.commandPrefix ?? "") + result.source) }
    }

    func updateSource(_ text: String) {
        guard current?.source != text else { return }
        current?.source = text
        current?.sourceEdited = true
    }

    /// Ручной выбор режима в панели. Запоминается для приложения, где идёт диктовка.
    func choose(_ newMode: TargetMode) {
        if let bundleID = targetBundleID { settings.appModePins[bundleID] = newMode }
        if current != nil { rerender(as: newMode) } else { mode = newMode }
        modeReason = "выбран для этого приложения"
    }

    /// Открыть последнюю задачу в панели снова.
    func reopen() {
        guard current != nil, !phase.isBusy else { return }
        focus = FocusSnapshot.capture(settings: settings)
        targetBundleID = focus?.bundleID
        targetAppName = focus?.appName ?? targetAppName
        current?.appName = targetAppName
        phase = .review
        PanelController.shared.show()
    }

    func pasteLast() {
        guard let text = current?.text else { return }
        focus = FocusSnapshot.capture(settings: settings)
        Task { await insert(text) }
    }

    // MARK: - Восстановление после сбоя

    func checkRecovery() {
        let size = (try? Self.journalURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let seconds = Double(size / 2) / Double(SpeechFormat.sampleRate)
        recoverableSeconds = seconds >= 1 ? seconds : nil
    }

    func recover() {
        guard !phase.isBusy, let samples = try? RecordingJournal.read(Self.journalURL), !samples.isEmpty else { return }
        focus = FocusSnapshot.capture(settings: settings)
        targetAppName = focus?.appName ?? ""
        mode = settings.autoDetectMode ? focus?.detectedMode ?? .universal : settings.manualMode
        phase = .processing(.transcribing)
        live = LiveText()
        targetBundleID = focus?.bundleID
        PanelController.shared.show()
        engines.prewarm()
        let started = Date.now
        work = Task { [weak self] in
            guard let self else { return }
            do {
                let engine = try self.engines.speechEngine()
                let session = DictationSession(engine: engine, detector: EngineHost.makeDetector(vadURL: self.engines.vadURL), options: self.dictationOptions)
                for start in stride(from: 0, to: samples.count, by: 16_000) {
                    await session.ingest(Array(samples[start..<min(samples.count, start + 16_000)]))
                }
                let transcript = try await session.finish()
                // Восстановленную запись всегда показываем: пользователь уже может быть в другом поле.
                try await self.process(source: transcript.text, kind: .speech, transcript: transcript, started: started,
                                       forcePreview: true)
                try? FileManager.default.removeItem(at: Self.journalURL)
                self.recoverableSeconds = nil
            } catch {
                self.fail(error.localizedDescription)
            }
        }
    }

    // MARK: - Состояние

    func demoSet(phase: Phase? = nil, mode: TargetMode? = nil, app: String? = nil, draft: String? = nil, result: WorkResult? = nil) {
        if let phase { self.phase = phase }
        if let mode { self.mode = mode }
        if let app { targetAppName = app }
        if let draft { liveDraft = draft }
        if let result { current = result }
        if phase == .listening {
            listeningSince = .now.addingTimeInterval(-7)
            startMeter()
        }
    }

    private func fail(_ message: String) {
        EventLog.write("failed \(message)")
        Sounds.error()
        finish(.failed(message))
    }

    private func startMeter() {
        meterTask?.cancel()
        meterTask = Task { [weak self] in
            while !Task.isCancelled, let self, self.phase == .listening {
                self.levelSnapshot = self.levels.values
                let recent = self.levelSnapshot.suffix(4).reduce(0, +) / 4
                self.glowLevel = self.glowLevel * 0.6 + recent * 0.4
                try? await Task.sleep(for: .milliseconds(33))
            }
        }
    }

    private func finish(_ final: Phase) {
        meterTask?.cancel()
        glowLevel = 0
        HotkeyCenter.shared.unregister(id: HotkeyID.cancel)
        listeningSince = nil
        phase = final
        resetTask?.cancel()
        switch final {
        case .idle:
            PanelController.shared.close()
        case .finished, .failed:
            let delay: Duration = if case .failed = final { .seconds(5) } else { .seconds(1.2) }
            resetTask = Task { [weak self] in
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self, !self.phase.isBusy else { return }
                self.phase = .idle
                PanelController.shared.close()
            }
        default:
            break
        }
    }
}

enum HotkeyID {
    static let toggle: UInt32 = 1
    static let selection: UInt32 = 2
    static let cancel: UInt32 = 3
}

extension DictationController {
    /// Демо-состояния для скриншотов. Ничего не записывает и не вставляет.
    func demo(_ scene: String) {
        let draft = Demo.sampleDraft
        let rewrite = RewriteResult(text: TaskRenderer.render(draft, for: .claudeCode, language: "ru"), draft: draft,
                                    report: FidelityReport(confirmed: 9), language: "ru", attempts: 1, overLimit: false,
                                    firstTokenSeconds: 0.1, totalSeconds: 3.2, outputTokens: 120, cachedTokens: 1100,
                                    tokensPerSecond: 30, raw: "")
        let transcript = Transcript(text: Demo.sampleSource, language: "ru", audioSeconds: 28, tailSeconds: 0.8,
                                    processingSeconds: 4.1, segments: 3)
        demoSet(mode: .claudeCode, app: "Ghostty")
        targetBundleID = "com.mitchellh.ghostty"
        let result = WorkResult(source: Demo.sampleSource, sourceKind: .speech, transcript: transcript, rewrite: rewrite,
                                mode: .claudeCode, text: rewrite.text, appName: "Ghostty", startedProcessing: .now)
        switch scene {
        case "panel-listening", "panel-listening-empty":
            if scene == "panel-listening" {
                live = LiveText(confirmed: "Так, смотри, у нас Laravel приложение, очередь на RabbitMQ. Надо чтобы воркер, когда падает,",
                                tentative: "ретраил пять раз с экспоненциальной задержкой")
            }
            demoSet(phase: .listening)
            Task { [levels] in
                var t = 0.0
                while true {
                    t += 0.11
                    levels.push(Float(0.35 + 0.3 * sin(t) + 0.25 * sin(t * 3.1)))
                    try? await Task.sleep(for: .milliseconds(33))
                }
            }
            PanelController.shared.show()
        case "panel-composing":
            current = result
            current?.text = ""
            demoSet(phase: .processing(.composing), draft: "Настрой повторные попытки для воркера очереди")
            PanelController.shared.show()
        case "panel-review", "panel-review-goal", "panel-review-edited":
            demoSet(result: result)
            demoSet(phase: .review)
            if scene == "panel-review-goal" { rerender(as: .claudeGoal) }
            if scene == "panel-review-edited" { current?.sourceEdited = true }
            PanelController.shared.show()
        case "panel-failed":
            demoSet(phase: .failed("Не расслышал ни слова. Проверьте микрофон в настройках."))
            PanelController.shared.show()
        default:
            break
        }
    }
}
