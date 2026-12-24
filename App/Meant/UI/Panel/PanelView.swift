import MeantCore
import MeantSpeech
import SwiftUI

/// Панель диктовки: живой текст во время речи, затем правка расшифровки и задачи, затем вставка.
struct PanelView: View {
    let controller: DictationController
    let settings: AppSettings

    static let radius: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelHeader(controller: controller, settings: settings)
            Group {
                switch controller.phase {
                case .listening, .processing(.transcribing):
                    LiveTextView(controller: controller)
                case .processing, .review:
                    ReviewView(controller: controller)
                case .failed(let message):
                    MessageRow(symbol: "exclamationmark.triangle.fill", color: .orange, text: message)
                case .finished(let message):
                    MessageRow(symbol: "checkmark.circle.fill", color: .green, text: message)
                case .idle:
                    Color.clear.frame(height: 0)
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            PanelFooter(controller: controller)
        }
        .frame(width: PanelController.width)
        // Лёгкий оттенок под стеклом: текст читается на любом фоне.
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.32), in: .rect(cornerRadius: Self.radius))
        .glassEffect(.regular, in: .rect(cornerRadius: Self.radius))
        .background(alignment: .center) {
            VoiceGlow(level: Double(controller.glowLevel), active: controller.phase == .listening, cornerRadius: Self.radius)
                .padding(-2)
        }
        .animation(.smooth(duration: 0.3), value: controller.phase)
        // Запас вокруг панели, чтобы свечение гасло само, а не обрезалось краем окна.
        .padding(PanelController.margin)
    }
}

// MARK: - Шапка

struct PanelHeader: View {
    let controller: DictationController
    let settings: AppSettings

    var body: some View {
        HStack(spacing: 10) {
            TargetAppIcon(bundleID: controller.targetBundleID)
            ModeMenu(controller: controller)
            if controller.mode == .claudeCode || controller.mode == .claudeGoal {
                GoalToggle(controller: controller)
            }
            Spacer(minLength: 8)
            status
            Button {
                controller.cancel()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .help("Закрыть (Esc)")
            .accessibilityLabel("Закрыть")
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 6)
    }

    @ViewBuilder private var status: some View {
        switch controller.phase {
        case .listening:
            HStack(spacing: 6) {
                Circle().fill(.red).frame(width: 7, height: 7)
                if let since = controller.listeningSince {
                    Text(since, style: .timer).monospacedDigit()
                }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.secondary)
        case .processing(let stage):
            Text(stage.title).font(.system(size: 12)).foregroundStyle(.secondary)
        case .review:
            if let result = controller.current { CharacterCounter(text: result.text, mode: result.mode) }
        default:
            EmptyView()
        }
    }
}

struct TargetAppIcon: View {
    let bundleID: String?

    var body: some View {
        Group {
            if let bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
            } else {
                AppGlyph(size: 22)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

struct ModeMenu: View {
    let controller: DictationController

    var body: some View {
        Menu {
            ForEach(TargetMode.allCases) { mode in
                Button {
                    controller.choose(mode)
                } label: {
                    Label(mode.title, systemImage: mode.symbol)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: controller.mode.symbol).foregroundStyle(controller.mode.tint)
                Text(controller.mode == .claudeGoal ? "Claude Code" : controller.mode.title)
                    .font(.system(size: 13, weight: .semibold))
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.tertiary)
            }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
        .help("Для какой системы готовить задачу. Выбор запоминается для этого приложения.")
    }
}

/// Для Claude Code: обычная задача или условие /goal. Запоминается для приложения.
struct GoalToggle: View {
    let controller: DictationController

    var body: some View {
        HStack(spacing: 2) {
            segment("Задача", selected: controller.mode == .claudeCode) { controller.choose(.claudeCode) }
            segment("/goal", selected: controller.mode == .claudeGoal) { controller.choose(.claudeGoal) }
        }
        .padding(2)
        .background(.primary.opacity(0.06), in: .capsule)
    }

    private func segment(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: selected ? .semibold : .regular))
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(selected ? AnyShapeStyle(.background.opacity(0.9)) : AnyShapeStyle(.clear), in: .capsule)
                .foregroundStyle(selected ? .primary : .secondary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Живой текст

struct LiveTextView: View {
    let controller: DictationController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView {
                Group {
                    if controller.live.isEmpty {
                        Text(controller.phase == .listening ? "Говорите — слова появятся здесь" : "Дописываю последние слова…")
                            .foregroundStyle(.tertiary)
                    } else {
                        Text(liveAttributed)
                    }
                }
                .font(.system(size: 18))
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.opacity)
                .animation(.easeOut(duration: 0.25), value: controller.live)
            }
            .defaultScrollAnchor(.bottom)
            .scrollIndicators(.never)
            .frame(minHeight: 56, maxHeight: 210)
            .fixedSize(horizontal: false, vertical: true)

            VoiceWave(levels: controller.levelSnapshot, tint: controller.mode.tint)
                .frame(height: 30)
                .opacity(controller.phase == .listening ? 1 : 0.25)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    private var liveAttributed: AttributedString {
        var confirmed = AttributedString(controller.live.confirmed)
        confirmed.foregroundColor = .primary
        guard !controller.live.tentative.isEmpty else { return confirmed }
        var tentative = AttributedString((controller.live.confirmed.isEmpty ? "" : " ") + controller.live.tentative)
        tentative.foregroundColor = Color.primary.opacity(0.62)
        return confirmed + tentative
    }
}

// MARK: - Правка и задача

struct ReviewView: View {
    let controller: DictationController
    @FocusState private var focus: Field?

    enum Field { case source, task }

    var body: some View {
        if let result = controller.current {
            VStack(alignment: .leading, spacing: 10) {
                label(result.sourceKind == .speech ? "Вы сказали" : "Исходный текст") {
                    if result.sourceEdited {
                        Button {
                            controller.regenerate()
                        } label: {
                            Label("Пересобрать задачу", systemImage: "arrow.clockwise")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .keyboardShortcut("r", modifiers: .command)
                        .disabled(controller.phase.isBusy)
                    }
                }
                // Поле само растёт по высоте текста: без обрезанной посередине строки.
                TextField("", text: Binding(get: { controller.current?.source ?? "" }, set: { controller.updateSource($0) }),
                          axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...5)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .focused($focus, equals: .source)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(.primary.opacity(0.045), in: .rect(cornerRadius: 12))
                    .accessibilityLabel("Расшифровка речи")

                label("Задача · \(result.mode.title)") { EmptyView() }
                ZStack(alignment: .topLeading) {
                    TextField("", text: Binding(get: { controller.current?.text ?? "" }, set: { controller.updateText($0) }),
                              axis: .vertical)
                        .textFieldStyle(.plain)
                        .lineLimit(2...16)
                        .font(.system(size: 16))
                        .lineSpacing(3)
                        .focused($focus, equals: .task)
                        .opacity(composing ? 0 : 1)
                        .accessibilityLabel("Задача")
                    if composing {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(controller.liveDraft.isEmpty ? "Собираю задачу…" : controller.liveDraft)
                                .font(.system(size: 16))
                                .foregroundStyle(.secondary)
                            Capsule().fill(.primary.opacity(0.07)).frame(width: 260, height: 8)
                            Capsule().fill(.primary.opacity(0.05)).frame(width: 180, height: 8)
                        }
                        .padding(.top, 2)
                        .overlay(Shimmer().clipShape(.rect(cornerRadius: 8)))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(.background.opacity(0.35), in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.primary.opacity(0.08)))

                if !composing { FidelityLine(result: result) }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
    }

    private var composing: Bool {
        if case .processing = controller.phase { return true }
        return false
    }

    private func label<Trailing: View>(_ title: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)
            Spacer()
            trailing()
        }
    }
}

/// Итог сверки одной строкой.
struct FidelityLine: View {
    /// «1 точная деталь», «3 точные детали», «9 точных деталей на месте».
    static func details(_ count: Int) -> String {
        let form = switch (count % 10, count % 100) {
        case (1, let tail) where tail != 11: "точная деталь"
        case (2...4, let tail) where !(12...14).contains(tail): "точные детали"
        default: "точных деталей"
        }
        return "\(count) \(form) на месте"
    }

    let result: WorkResult

    var body: some View {
        if let rewrite = result.rewrite {
            let report = rewrite.report
            let (symbol, color, text): (String, Color, String) =
                if !report.invented.isEmpty { ("exclamationmark.octagon.fill", .red, "Нет в речи: " + report.invented.joined(separator: ", ")) }
                else if !report.missing.isEmpty { ("exclamationmark.triangle.fill", .orange, "Не нашёл в задаче: " + report.missing.joined(separator: ", ")) }
                else if rewrite.overLimit { ("ruler", .red, "Длиннее лимита \(result.mode.hardLimit ?? 0) знаков") }
                else if !rewrite.draft.verbatim.isEmpty { ("text.append", .blue, "Часть речи добавлена дословно: модель её не передала") }
                else { ("checkmark.seal.fill", .green, report.confirmed > 0 ? "Сверено с речью: \(Self.details(report.confirmed))" : "Сверено с речью") }
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: symbol).foregroundStyle(color)
                Text(text).foregroundStyle(.secondary).lineLimit(2)
            }
            .font(.system(size: 12))
            if let question = rewrite.draft.question {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "questionmark.bubble.fill").foregroundStyle(.blue)
                    Text(question).foregroundStyle(.secondary)
                }
                .font(.system(size: 12))
            }
        }
    }
}

struct MessageRow: View {
    let symbol: String
    let color: Color
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(color)
            Text(text).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

// MARK: - Подвал

struct PanelFooter: View {
    let controller: DictationController

    var body: some View {
        HStack(spacing: 8) {
            switch controller.phase {
            case .listening:
                hint(["↩"], "готово")
                hint(["Esc"], "отмена")
                Spacer()
                Button {
                    controller.stop()
                } label: {
                    Label("Готово", systemImage: "checkmark")
                }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
            case .review:
                Button {
                    controller.insertSource()
                } label: {
                    Text("Вставить речь")
                }
                .buttonStyle(.glass)
                .keyboardShortcut(.return, modifiers: [.command, .option])
                .help("Вставить расшифровку без обработки (⌥⌘↩)")
                Spacer()
                hint(["Esc"], "закрыть")
                Button {
                    controller.insertTask()
                } label: {
                    HStack(spacing: 8) {
                        Text(insertTitle)
                        Text("⌘↩").font(.system(size: 12, weight: .medium)).opacity(0.7)
                    }
                }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .help("Вставить задачу (⌘↩)")
                // ↩ тоже вставляет, если курсор не стоит в поле правки.
                Button("", action: controller.insertTask).keyboardShortcut(.defaultAction).opacity(0).frame(width: 0, height: 0)
            case .processing:
                ProgressView().controlSize(.small)
                Spacer()
                hint(["Esc"], "отмена")
            case .failed, .finished:
                Spacer()
                Button("Закрыть") { controller.cancel() }.buttonStyle(.glass)
            case .idle:
                EmptyView()
            }
            Button("", action: controller.cancel).keyboardShortcut(.cancelAction).opacity(0).frame(width: 0, height: 0)
        }
        .controlSize(.large)
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 16)
    }

    private var insertTitle: String {
        let app = controller.current?.appName ?? ""
        return app.isEmpty ? "Вставить" : "Вставить в \(app)"
    }

    private func hint(_ keys: [String], _ text: String) -> some View {
        HStack(spacing: 5) {
            KeyCaps(parts: keys, compact: true)
            Text(text).font(.system(size: 11)).foregroundStyle(.tertiary)
        }
    }
}

struct CharacterCounter: View {
    let text: String
    let mode: TargetMode

    var body: some View {
        let count = TextLength.count(text)
        let limit = mode.hardLimit
        let over = limit.map { count > $0 } ?? false
        // Интерфейс русский: числа по-русски («4 000»), а не по региону системы («4.000» в en_ES).
        let style = IntegerFormatStyle<Int>.number.locale(Locale(identifier: "ru_RU"))
        Text(limit.map { "\(count.formatted(style)) / \($0.formatted(style))" } ?? "\(count.formatted(style)) зн.")
            .monospacedDigit()
            .font(.system(size: 12, weight: over ? .semibold : .regular))
            .foregroundStyle(over ? .red : .secondary)
    }
}
