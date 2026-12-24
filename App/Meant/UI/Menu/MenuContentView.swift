import MeantCore
import SwiftUI

/// Окно из строки меню. Одно главное действие; режим и язык — по строке, остальное живёт в панели диктовки.
struct MenuContentView: View {
    let controller: DictationController
    @Bindable var settings: AppSettings
    let history: HistoryStore
    let models: ModelStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DictateButton(controller: controller, settings: settings)
            if let notice { NoticeRow(symbol: notice.symbol, text: notice.text) }
            if let seconds = controller.recoverableSeconds { recoveryBanner(seconds) }
            options
            if !history.items.isEmpty { recent }
            footer
        }
        .padding(12)
        .frame(width: 304)
    }

    /// Строка состояния появляется, только когда есть что сказать: в обычном случае окно молчит.
    private var notice: (symbol: String, text: String)? {
        if case .failed(let message) = controller.phase { return ("exclamationmark.triangle.fill", message) }
        if !ModelCatalog.speech.contains(where: models.isReady) { return ("arrow.down.circle.fill", "Нужно скачать модель распознавания") }
        if settings.provider != .local { return ("cloud.fill", "Текст обрабатывает \(settings.provider.title)") }
        return nil
    }

    private var options: some View {
        VStack(spacing: 0) {
            OptionRow(title: "Система") {
                Picker("Система", selection: modeSelection) {
                    Text("Авто").tag(TargetMode?.none)
                    Divider()
                    ForEach(TargetMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.symbol).tag(Optional(mode))
                    }
                }
                .help("Авто: режим выбирается по приложению, где вы диктуете")
            }
            Divider().padding(.leading, 12)
            OptionRow(title: "Язык задачи") {
                LanguagePicker(selection: $settings.outputLanguage, automaticTitle: "Как в речи")
            }
            Divider().padding(.leading, 12)
            MenuRow(action: { controller.processSelection() }) {
                Text("Задача из выделения").lineLimit(1)
                Spacer(minLength: 8)
                KeyCaps(parts: settings.selectionShortcut.parts, compact: true)
            }
            .disabled(controller.phase.isBusy)
        }
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 14))
        .clipShape(.rect(cornerRadius: 14))
    }

    private var modeSelection: Binding<TargetMode?> {
        Binding(get: { settings.autoDetectMode ? nil : settings.manualMode }, set: { mode in
            settings.autoDetectMode = mode == nil
            if let mode { settings.manualMode = mode }
        })
    }

    private func recoveryBanner(_ seconds: Double) -> some View {
        HStack {
            Text(String(format: "Прерванная диктовка, %.0f с", seconds)).font(.system(size: 12))
            Spacer()
            Button("Восстановить") { controller.recover() }.controlSize(.small)
        }
        .padding(10)
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: 14))
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Недавние")
                Spacer()
                if controller.current != nil {
                    Button("Открыть последнюю") { DictationController.shared.reopen() }
                        .buttonStyle(.plain)
                }
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.bottom, 2)
            ForEach(history.items.prefix(3)) { RecentRow(item: $0) }
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            FooterButton(symbol: "gearshape", title: "Настройки") { SettingsWindow.shared.show() }
                .keyboardShortcut(",", modifiers: .command)
            Spacer()
            FooterButton(symbol: "power", title: "Выйти") { AppDelegate.quit() }
                .keyboardShortcut("q", modifiers: .command)
        }
    }
}

/// Главная кнопка: во время записи становится красной и останавливает диктовку.
private struct DictateButton: View {
    let controller: DictationController
    let settings: AppSettings
    @State private var hovering = false

    private var listening: Bool { controller.phase == .listening }

    var body: some View {
        Button {
            controller.toggle()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: listening ? "stop.fill" : "mic.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 22)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    Text(listening ? "Закончить" : "Диктовать").font(.system(size: 15, weight: .semibold))
                    Text(hint).font(.system(size: 11)).opacity(0.75).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(fill, in: .rect(cornerRadius: 18))
            .brightness(hovering ? 0.05 : 0)
            .contentShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .disabled(controller.phase.isBusy && !listening)
        .accessibilityLabel(listening ? "Закончить диктовку" : "Диктовать задачу")
    }

    private var hint: String {
        let toggle = settings.toggleShortcut.parts.joined(separator: " ")
        if settings.pushToTalk == .off { return toggle }
        return listening ? "\(settings.pushToTalk.short) — ещё раз" : "\(settings.pushToTalk.short): коснитесь или держите"
    }

    private var fill: LinearGradient {
        let colors = listening
            ? [Color(red: 0.96, green: 0.34, blue: 0.36), Color(red: 0.80, green: 0.18, blue: 0.30)]
            : [Color(red: 0.44, green: 0.38, blue: 0.98), Color(red: 0.31, green: 0.22, blue: 0.82)]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct NoticeRow: View {
    let symbol: String
    let text: String

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
    }
}

private struct OptionRow<Control: View>: View {
    let title: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack {
            Text(title).font(.system(size: 13))
            Spacer(minLength: 8)
            control
                .labelsHidden()
                .pickerStyle(.menu)
                .buttonStyle(.borderless)
                .fixedSize()
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(height: 36)
    }
}

/// Строка-кнопка с подсветкой под курсором, как пункт меню.
private struct MenuRow<Content: View>: View {
    let action: () -> Void
    @ViewBuilder let content: Content
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) { content }
                .font(.system(size: 13))
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                .background(.primary.opacity(hovering ? 0.08 : 0))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Недавняя задача: щелчок копирует её.
private struct RecentRow: View {
    let item: HistoryItem
    @State private var copied = false

    var body: some View {
        MenuRow {
            PasteService.copyToClipboard(item.result)
            copied = true
            Task {
                try? await Task.sleep(for: .seconds(1.4))
                copied = false
            }
        } content: {
            Image(systemName: copied ? "checkmark" : item.mode.symbol)
                .foregroundStyle(copied ? .green : item.mode.tint)
                .frame(width: 16)
                .contentTransition(.symbolEffect(.replace))
            Text(copied ? "Скопировано" : title).lineLimit(1)
            Spacer(minLength: 8)
            Text(age)
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .fixedSize()
        }
        .clipShape(.rect(cornerRadius: 10))
        .help("Скопировать задачу")
        .accessibilityLabel("Скопировать: \(title)")
    }

    /// «27 мин», «3 ч», «2 дн».
    private var age: String {
        let minutes = Int(Date.now.timeIntervalSince(item.date) / 60)
        return switch minutes {
        case ..<1: "сейчас"
        case ..<60: "\(minutes) мин"
        case ..<1440: "\(minutes / 60) ч"
        default: "\(minutes / 1440) дн"
        }
    }

    private var title: String { item.result.split(separator: "\n").first.map(String.init) ?? "" }
}

private struct FooterButton: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 12))
                .foregroundStyle(hovering ? .primary : .secondary)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(.primary.opacity(hovering ? 0.07 : 0), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct LanguagePicker: View {
    @Binding var selection: String?
    let automaticTitle: String

    static let languages = ["ru", "en", "uk", "de", "fr", "es", "it", "pt", "pl", "tr", "nl", "zh", "ja", "ko"]

    var body: some View {
        Picker("", selection: $selection) {
            Text(automaticTitle).tag(String?.none)
            Divider()
            ForEach(Self.languages, id: \.self) { code in
                Text(Self.name(code)).tag(Optional(code))
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
    }

    static func name(_ code: String) -> String {
        let russian = Locale(identifier: "ru_RU")
        return (russian.localizedString(forLanguageCode: code) ?? code).capitalized(with: russian)
    }
}

/// Значок приложения, нарисованный кодом: тот же, что в Dock и Finder.
struct AppGlyph: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.42, green: 0.36, blue: 0.98), Color(red: 0.18, green: 0.12, blue: 0.55)],
                                     startPoint: .top, endPoint: .bottom))
            HStack(spacing: size * 0.06) {
                ForEach(Array([0.3, 0.62, 0.42].enumerated()), id: \.offset) { _, height in
                    Capsule().fill(.white).frame(width: size * 0.075, height: size * height)
                }
                VStack(alignment: .leading, spacing: size * 0.07) {
                    ForEach(Array([0.26, 0.2, 0.14].enumerated()), id: \.offset) { _, width in
                        Capsule().fill(.white.opacity(0.92)).frame(width: size * width, height: size * 0.075)
                    }
                }
                .padding(.leading, size * 0.04)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
