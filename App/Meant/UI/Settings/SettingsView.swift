import MeantCore
import MeantSpeech
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let models: ModelStore
    let history: HistoryStore
    /// Раздел при открытии — для демо-снимков.
    static var initialTab = "general"
    @State private var selection: SettingsPane? = SettingsPane(rawValue: SettingsView.initialTab) ?? .general

    var body: some View {
        NavigationSplitView {
            List(SettingsPane.allCases, selection: $selection) { pane in
                Label(pane.title, systemImage: pane.symbol).tag(pane)
            }
            .navigationSplitViewColumnWidth(190)
        } detail: {
            Group {
                switch selection ?? .general {
                case .general: GeneralSettings(settings: settings)
                case .modes: ModeSettings(settings: settings)
                case .language: LanguageSettings(settings: settings)
                case .vocabulary: VocabularySettings(settings: settings)
                case .models: ModelSettings(settings: settings, models: models)
                case .privacy: PrivacySettings(settings: settings, history: history)
                case .about: AboutView()
                }
            }
            .navigationTitle((selection ?? .general).title)
        }
        .frame(minWidth: 760, minHeight: 540)
    }
}

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, modes, language, vocabulary, models, privacy, about
    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "Общие"
        case .modes: "Режимы"
        case .language: "Язык"
        case .vocabulary: "Словарь"
        case .models: "Модели"
        case .privacy: "Приватность"
        case .about: "О Meant"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .modes: "square.grid.2x2"
        case .language: "globe"
        case .vocabulary: "character.book.closed"
        case .models: "cpu"
        case .privacy: "lock.shield"
        case .about: "info.circle"
        }
    }
}

// MARK: - Общие

struct GeneralSettings: View {
    @Bindable var settings: AppSettings
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var devices = AudioCapture.devices

    var body: some View {
        Form {
            Section("Сочетания клавиш") {
                Picker("Клавиша диктовки", selection: $settings.pushToTalk) {
                    ForEach(PushToTalkKey.allCases) { Text($0.title).tag($0) }
                }
                Text("Коснитесь — запись начнётся, коснитесь ещё раз — закончится. Держите — запись идёт, пока клавиша нажата. Esc отменяет.")
                    .font(.caption).foregroundStyle(.secondary)
                LabeledContent("Диктовать сочетанием") {
                    ShortcutRecorder(shortcut: $settings.toggleShortcut)
                }
                LabeledContent("Выделенный текст → задача") {
                    ShortcutRecorder(shortcut: $settings.selectionShortcut)
                }
                if let conflict = settings.toggleShortcut.knownConflict ?? settings.selectionShortcut.knownConflict {
                    Label(conflict + ". Откроются оба окна.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
                Text("Сочетания работают и без «Универсального доступа».")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Результат") {
                Picker("После диктовки", selection: $settings.afterDictation) {
                    ForEach(AfterDictation.allCases) { Text($0.title).tag($0) }
                }
                Text("Если в задаче есть вопрос, расхождение с речью или превышен лимит, панель покажет её перед вставкой в любом случае.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Превращать речь в задачу", isOn: $settings.rewriteEnabled)
                Text("Если выключить, вставляется очищенная расшифровка без языковой модели.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Звук и вид") {
                Picker("Микрофон", selection: $settings.inputDeviceID) {
                    Text("Системный по умолчанию").tag(String?.none)
                    ForEach(devices) { Text($0.name).tag(Optional($0.id)) }
                }
                Toggle("Звуки начала и конца записи", isOn: $settings.soundsEnabled)
                Picker("Оформление", selection: $settings.appearance) {
                    ForEach(AppearanceChoice.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Открывать при входе в систему", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }
        }
        .formStyle(.grouped)
        .onChange(of: settings.toggleShortcut) { AppDelegate.shared?.registerHotkeys() }
        .onChange(of: settings.selectionShortcut) { AppDelegate.shared?.registerHotkeys() }
        .onChange(of: settings.pushToTalk) { AppDelegate.shared?.registerHotkeys() }
    }
}

/// Запись сочетания: нажмите кнопку, затем нужные клавиши.
struct ShortcutRecorder: View {
    @Binding var shortcut: Shortcut
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            recording ? stop() : start()
        } label: {
            if recording {
                Text("Нажмите сочетание…").foregroundStyle(.secondary).frame(minWidth: 120)
            } else {
                KeyCaps(parts: shortcut.parts).frame(minWidth: 120)
            }
        }
        .help("Нажмите, затем введите новое сочетание. Нужен хотя бы один из ⌃ ⌥ ⌘")
        .onDisappear(perform: stop)
    }

    private func start() {
        recording = true
        HotkeyCenter.shared.unregister(id: HotkeyID.toggle)
        HotkeyCenter.shared.unregister(id: HotkeyID.selection)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if event.keyCode == 53, flags.isEmpty {
                stop()
                return nil
            }
            guard !flags.intersection([.command, .option, .control]).isEmpty else { return nil }
            shortcut = Shortcut(keyCode: UInt32(event.keyCode), modifiers: flags.rawValue)
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if recording { AppDelegate.shared?.registerHotkeys() }
        recording = false
    }
}

// MARK: - Режимы

struct ModeSettings: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                Toggle("Определять систему по активному приложению", isOn: $settings.autoDetectMode)
                if !settings.autoDetectMode {
                    Picker("Режим", selection: $settings.manualMode) {
                        ForEach(TargetMode.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                }
            } footer: {
                Text("Терминал с Claude Code → Claude Code, ChatGPT → ChatGPT, Gemini → Gemini, Cursor → Cursor. /goal выбирается только вручную.")
            }
            Section("Как пишется задача") {
                ForEach(TargetMode.allCases) { mode in
                    HStack(spacing: 10) {
                        ModeBadge(mode: mode, size: 24)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(mode.title)
                            Text(mode.summary).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section {
                if settings.appModePins.isEmpty {
                    Text("Нет закреплённых приложений").foregroundStyle(.secondary)
                }
                ForEach(settings.appModePins.keys.sorted(), id: \.self) { bundleID in
                    Picker(selection: Binding(get: { settings.appModePins[bundleID] ?? .universal },
                                              set: { settings.appModePins[bundleID] = $0 })) {
                        ForEach(TargetMode.allCases) { Text($0.title).tag($0) }
                    } label: {
                        HStack {
                            Text(appName(bundleID))
                            Button {
                                settings.appModePins[bundleID] = nil
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Убрать")
                        }
                    }
                }
                Button("Добавить приложение…", action: addApp)
            } header: {
                Text("Свой режим для приложения")
            } footer: {
                Text("Например, Claude.app с вкладкой Code: закрепите за ним Claude Code.")
            }
        }
        .formStyle(.grouped)
    }

    private func appName(_ bundleID: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
            FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "")
        } ?? bundleID
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
        settings.appModePins[bundleID] = .universal
    }
}

// MARK: - Язык

struct LanguageSettings: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                LabeledContent("Язык речи") {
                    LanguagePicker(selection: $settings.speechLanguage, automaticTitle: "Определять автоматически").fixedSize()
                }
            } header: {
                Text("Распознавание")
            }
            if settings.speechLanguage == nil {
                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 8) {
                        ForEach(LanguagePicker.languages, id: \.self) { code in
                            Toggle(LanguagePicker.name(code), isOn: Binding(
                                get: { settings.candidateLanguages.contains(code) },
                                set: { on in
                                    if on { settings.candidateLanguages.append(code) } else { settings.candidateLanguages.removeAll { $0 == code } }
                                }))
                            .toggleStyle(.checkbox)
                        }
                    }
                } header: {
                    Text("Автоопределение выбирает из")
                } footer: {
                    Text(settings.candidateLanguages.isEmpty
                         ? "Ничего не отмечено — Whisper выбирает из всех 99 языков. Отметьте свои языки, если автоопределение ошибается. Английские термины в русской речи распознаются и так."
                         : "Отмечено: \(settings.candidateLanguages.count). Речь на других языках будет распознаваться как один из отмеченных.")
                }
            }
            Section("Результат") {
                LabeledContent("Язык задачи") {
                    LanguagePicker(selection: $settings.outputLanguage, automaticTitle: "Как в речи").fixedSize()
                }
                Text("Можно говорить по-русски и получать задачу по-английски. Код, пути и названия не переводятся.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Словарь

struct VocabularySettings: View {
    @Bindable var settings: AppSettings
    @State private var newTerm = ""

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Laravel, RabbitMQ, docker-compose…", text: $newTerm)
                        .onSubmit(add)
                    Button("Добавить", action: add).disabled(newTerm.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ForEach(settings.vocabulary, id: \.self) { term in
                    HStack {
                        Text(term)
                        Spacer()
                        Button {
                            settings.vocabulary.removeAll { $0 == term }
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Удалить \(term)")
                    }
                }
            } header: {
                Text("Термины и названия")
            } footer: {
                Text("Слова из словаря подсказываются распознаванию и модели: так «ларавел» станет Laravel, а название вашего сервиса не исказится.")
            }
        }
        .formStyle(.grouped)
    }

    private func add() {
        let terms = newTerm.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        for term in terms where !settings.vocabulary.contains(term) { settings.vocabulary.append(term) }
        newTerm = ""
    }
}

// MARK: - Модели

struct ModelSettings: View {
    @Bindable var settings: AppSettings
    let models: ModelStore
    @State private var openAIKey = Keychain.read("openai-compatible") ?? ""
    @State private var anthropicKey = Keychain.read("anthropic") ?? ""

    var body: some View {
        Form {
            Section {
                ModelRow(spec: ModelCatalog.gigaAM, models: models)
                if models.isReady(ModelCatalog.gigaAM), models.isReady(ModelCatalog.whisperTurbo) {
                    Toggle("Сверять русскую речь двумя моделями", isOn: $settings.useGigaAM)
                        .help("GigaAM точнее слышит живую речь, Whisper — английские термины. Выключите, чтобы сэкономить память.")
                }
                ModelRow(spec: ModelCatalog.whisperTurbo, models: models)
                ModelRow(spec: ModelCatalog.sileroVAD, models: models)
            } header: {
                Text("Распознавание речи — всегда на этом Mac")
            }
            Section {
                Picker("Кто превращает речь в задачу", selection: $settings.provider) {
                    ForEach(ProviderKind.allCases) { Text($0.title).tag($0) }
                }
                switch settings.provider {
                case .local:
                    ForEach(ModelCatalog.languageModels) { spec in
                        ModelRow(spec: spec, models: models, selected: settings.localModelID == spec.id) {
                            settings.localModelID = spec.id
                        }
                    }
                case .openAICompatible:
                    TextField("Адрес", text: $settings.remoteBaseURL, prompt: Text("http://127.0.0.1:11434/v1/"))
                    TextField("Модель", text: $settings.remoteModel, prompt: Text("qwen3:4b"))
                    SecureField("Ключ API (если нужен)", text: $openAIKey)
                        .onChange(of: openAIKey) { _, value in Keychain.write(value, "openai-compatible") }
                    Text("Подходит Ollama, LM Studio, OpenAI, Groq, OpenRouter. Текст задачи уходит на этот адрес.")
                        .font(.caption).foregroundStyle(.secondary)
                case .anthropic:
                    TextField("Модель", text: $settings.anthropicModel)
                    SecureField("Ключ API", text: $anthropicKey)
                        .onChange(of: anthropicKey) { _, value in Keychain.write(value, "anthropic") }
                    Text("Расшифровка речи отправляется в Anthropic. Ключ хранится в связке ключей macOS.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } header: {
                Text("Языковая модель")
            } footer: {
                if settings.provider == .local {
                    Text("Свободно на диске: \(ModelStore.format(models.freeBytes)). Модель выгружается из памяти после \(settings.idleUnloadMinutes) мин простоя.")
                }
            }
            Section("Память") {
                Stepper("Выгружать модели через \(settings.idleUnloadMinutes) мин простоя", value: $settings.idleUnloadMinutes, in: 1...120)
            }
        }
        .formStyle(.grouped)
        .onAppear { models.refresh() }
    }
}

struct ModelRow: View {
    let spec: ModelSpec
    let models: ModelStore
    var selected = false
    var select: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if let select {
                Button(action: select) {
                    Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(selected ? Color.accentColor : .secondary)
                }
                .buttonStyle(.borderless)
                .disabled(!models.isReady(spec))
                .accessibilityLabel("Использовать \(spec.title)")
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(spec.title)
                    if spec.verified {
                        Text("проверена").font(.caption2).padding(.horizontal, 5).padding(.vertical, 1)
                            .background(.green.opacity(0.15), in: .capsule).foregroundStyle(.green)
                    }
                }
                Text(spec.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if case .failed(let message) = models.status(spec) {
                    Text(message).font(.caption).foregroundStyle(.red)
                }
            }
            Spacer()
            control
        }
    }

    @ViewBuilder private var control: some View {
        switch models.status(spec) {
        case .ready:
            Label("Готово", systemImage: "checkmark.circle.fill").labelStyle(.iconOnly).foregroundStyle(.green)
                .help("Скачана: \(ModelStore.format(spec.bytes))")
        case .downloading(let progress):
            HStack {
                ProgressView(value: progress).frame(width: 90)
                Button {
                    models.cancel(spec)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Остановить загрузку")
            }
        case .missing, .failed:
            Button("Скачать · \(ModelStore.format(spec.bytes))") { models.download(spec) }
        }
    }
}

// MARK: - Приватность

struct PrivacySettings: View {
    @Bindable var settings: AppSettings
    let history: HistoryStore

    var body: some View {
        Form {
            Section("Что и куда уходит") {
                Label("Звук распознаётся на этом Mac и никуда не отправляется", systemImage: "waveform.badge.checkmark")
                Label(settings.provider == .local ? "Текст превращается в задачу тоже на этом Mac" : "Текст задачи уходит в \(settings.provider.title)",
                      systemImage: settings.provider == .local ? "lock.fill" : "network")
                Label("Сеть нужна только для загрузки моделей", systemImage: "arrow.down.circle")
                Label("Экран и другие окна не читаются: только заголовок активного окна, чтобы выбрать режим", systemImage: "eye.slash")
                Label("Нет аккаунта, аналитики и телеметрии", systemImage: "person.crop.circle.badge.xmark")
            }
            Section {
                Toggle("Хранить последние 50 задач", isOn: $settings.keepHistory)
                Button("Очистить историю (\(history.items.count))", role: .destructive) { history.clear() }
                    .disabled(history.items.isEmpty)
            } header: {
                Text("История")
            } footer: {
                Text("Запись звука хранится только до конца обработки, чтобы диктовка пережила сбой, и затем удаляется.")
            }
        }
        .formStyle(.grouped)
    }
}

struct AboutView: View {
    var body: some View {
        VStack(spacing: 14) {
            AppGlyph(size: 84)
            Text("Meant").font(.system(size: 26, weight: .semibold))
            Text("Говорите как думаете — получайте задачу, как если бы готовились к ней час.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            Text("Версия \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                .font(.caption).foregroundStyle(.tertiary)
            Divider().frame(width: 260)
            VStack(alignment: .leading, spacing: 4) {
                Text("whisper.cpp и llama.cpp — MIT, ggml-org")
                Text("transcribe.cpp — MIT; GigaAM-v4 — MIT, Сбер")
                Text("Whisper large-v3 turbo — MIT, OpenAI")
                Text("Qwen3.5 4B и Qwen3 4B — Apache 2.0, Alibaba; Gemma 4 — Apache 2.0, Google")
                Text("Silero VAD — MIT")
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
