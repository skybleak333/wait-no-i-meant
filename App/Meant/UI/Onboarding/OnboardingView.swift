import AVFoundation
import MeantSpeech
import SwiftUI

/// Первый запуск: два разрешения, модели и сочетание клавиш.
struct OnboardingView: View {
    let settings: AppSettings
    let models: ModelStore
    let onDone: () -> Void

    @State private var microphone = AVCaptureDevice.authorizationStatus(for: .audio)
    @State private var accessibility = Accessibility.isTrusted

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                AppGlyph(size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Добро пожаловать в Meant").font(.system(size: 22, weight: .semibold))
                    Text("Говорите как думаете. Meant уберёт лишнее и сформулирует задачу для нейросети.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(spacing: 10) {
                StepRow(number: 1, title: "Микрофон", detail: "Слушаю только во время диктовки. Речь распознаётся на этом Mac.",
                        done: microphone == .authorized) {
                    if microphone == .notDetermined {
                        Button("Разрешить") {
                            Task {
                                _ = await AudioCapture.requestAccess()
                                microphone = AVCaptureDevice.authorizationStatus(for: .audio)
                            }
                        }
                    } else if microphone != .authorized {
                        Button("Открыть настройки") { open("Privacy_Microphone") }
                    }
                }
                StepRow(number: 2, title: "Универсальный доступ",
                        detail: "Чтобы вставлять текст в поле, где вы работаете, и брать выделенный текст.",
                        done: accessibility) {
                    Button("Открыть настройки") {
                        Accessibility.requestTrust()
                        open("Privacy_Accessibility")
                    }
                }
                StepRow(number: 3, title: "Модели", detail: modelsDetail, done: speechReady && languageReady) {
                    if !speechReady || !languageReady {
                        Button(downloading ? "Загружаю…" : "Скачать") {
                            for spec in ModelCatalog.required + [ModelCatalog.languageModel(id: settings.localModelID)] where !models.isReady(spec) {
                                models.download(spec)
                            }
                        }
                        .disabled(downloading)
                    }
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "keyboard").foregroundStyle(.secondary)
                Text("Нажмите")
                if settings.pushToTalk == .off {
                    KeyCaps(parts: settings.toggleShortcut.parts)
                } else {
                    KeyCaps(parts: [settings.pushToTalk.short.lowercased()])
                }
                Text("и говорите, ещё раз — закончить.")
            }
            .font(.system(size: 13))
            HStack {
                Spacer()
                Button("Готово", action: onDone)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 34)
        .padding(.bottom, 24)
        .frame(width: 560)
        // Разрешения выдаются в Системных настройках: раз в секунду смотрим, не появились ли они.
        .task {
            while !Task.isCancelled {
                accessibility = Accessibility.isTrusted
                microphone = AVCaptureDevice.authorizationStatus(for: .audio)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var speechReady: Bool { ModelCatalog.speech.allSatisfy(models.isReady) }
    private var languageReady: Bool {
        settings.provider != .local || models.isReady(ModelCatalog.languageModel(id: settings.localModelID))
    }
    private var downloading: Bool {
        (ModelCatalog.required + ModelCatalog.languageModels).contains {
            if case .downloading = models.status($0) { true } else { false }
        }
    }

    private var modelsDetail: String {
        let progress = (ModelCatalog.required + ModelCatalog.languageModels).compactMap { spec -> String? in
            if case .downloading(let value) = models.status(spec) { return "\(spec.title): \(Int(value * 100))%" }
            if case .failed(let message) = models.status(spec) { return message }
            return nil
        }
        if !progress.isEmpty { return progress.joined(separator: " · ") }
        if speechReady && languageReady { return "Распознавание и языковая модель на месте. Работает без интернета." }
        let missing = (ModelCatalog.required + [ModelCatalog.languageModel(id: settings.localModelID)]).filter { !models.isReady($0) }
        let size = missing.map(\.bytes).reduce(0, +)
        return "Один раз скачать \(ModelStore.format(size)). Дальше всё работает без интернета."
    }

    private func open(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }
}

struct StepRow<Accessory: View>: View {
    let number: Int
    let title: String
    let detail: String
    let done: Bool
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(done ? Color.green.opacity(0.18) : Color.primary.opacity(0.06))
                if done {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.green)
                } else {
                    Text("\(number)").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                }
            }
            .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if !done { accessory.controlSize(.small) }
        }
        .padding(12)
        .background(.background.secondary, in: .rect(cornerRadius: 12))
        .animation(.smooth, value: done)
    }
}
