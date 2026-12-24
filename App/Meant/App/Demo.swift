import AppKit
import MeantCore
import MeantSpeech
import SwiftUI

/// Состояния интерфейса по аргументам запуска — для скриншотов и проверки дизайна без настоящей диктовки.
/// `--demo panel-listening|panel-composing|panel-review|panel-review-goal|panel-failed|menu|onboarding|settings-<раздел>|paste`
/// `--appearance light|dark`
enum Demo {
    private static var demoPanel: NSPanel?

    static var appearanceOverride: NSAppearance? {
        guard let value = argument("--appearance") else { return nil }
        return NSAppearance(named: value == "dark" ? .darkAqua : .aqua)
    }

    /// Возвращает `true`, если включён демо-режим.
    static func run() -> Bool {
        guard let scene = argument("--demo") else { return false }
        if ProcessInfo.processInfo.environment["MEANT_BACKDROP"] != nil { showBackdrop() }
        DictationController.shared.demo(scene)
        switch scene {
        case "onboarding": AppDelegate.shared?.showOnboarding()
        case "menu":
            // То же содержимое, что в окне из строки меню: для снимка, когда строка меню скрыта полноэкранным приложением.
            let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 304, height: 600), styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            panel.titlebarAppearsTransparent = true
            panel.titleVisibility = .hidden
            panel.standardWindowButton(.closeButton)?.isHidden = true
            panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
            panel.standardWindowButton(.zoomButton)?.isHidden = true
            let view = MenuContentView(controller: .shared, settings: .shared, history: .shared, models: .shared)
                .background(.regularMaterial, in: .rect(cornerRadius: 22))
            let host = NSHostingView(rootView: view)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.contentView = host
            let fitting = host.fittingSize
            panel.setContentSize(fitting.height > 100 ? fitting : NSSize(width: 304, height: 620))
            panel.center()
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.level = .floating
            panel.hidesOnDeactivate = false
            demoPanel = panel
            panel.orderFrontRegardless()
        case "paste":
            // Проверка вставки в настоящее приложение: через паузу берёт активное окно, определяет режим и вставляет
            // текст из MEANT_PASTE_TEXT тем же кодом, что после диктовки. Enter не нажимается.
            let environment = ProcessInfo.processInfo.environment
            let text = environment["MEANT_PASTE_TEXT"].flatMap { try? String(contentsOfFile: $0, encoding: .utf8) } ?? ""
            let delay = Double(environment["MEANT_PASTE_DELAY"] ?? "4") ?? 4
            Task {
                try? await Task.sleep(for: .seconds(delay))
                let snapshot = FocusSnapshot.capture(settings: .shared)
                let mode = environment["MEANT_PASTE_MODE"].flatMap(TargetMode.init(rawValue:)) ?? snapshot.detectedMode
                EventLog.write("focus app=\(snapshot.bundleID ?? "-") title=\(snapshot.windowTitle ?? "-") detected=\(snapshot.detectedMode.rawValue) reason=\(snapshot.reason)")
                let outcome = await PasteService.paste(text, into: snapshot.application, mode: mode)
                EventLog.write("demo-paste outcome=\(outcome) mode=\(mode.rawValue) chars=\(text.count)")
                try? await Task.sleep(for: .seconds(1))
                AppDelegate.quit()
            }
        case "settings": SettingsWindow.shared.show()
        case let name where name.hasPrefix("settings-"):
            SettingsView.initialTab = String(name.dropFirst("settings-".count))
            SettingsWindow.shared.show()
        default: break
        }
        return true
    }

    /// Нейтральный фон под окном: на снимках не должно быть чужого экрана.
    private static func showBackdrop() {
        guard let screen = NSScreen.main else { return }
        let window = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.title = "Backdrop"
        window.hidesOnDeactivate = false
        window.level = .floating
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let dark = argument("--appearance") != "light"
        let colors: [Color] = dark
            ? [Color(red: 0.07, green: 0.08, blue: 0.16), Color(red: 0.20, green: 0.13, blue: 0.34), Color(red: 0.05, green: 0.15, blue: 0.24)]
            : [Color(red: 0.86, green: 0.90, blue: 0.98), Color(red: 0.95, green: 0.88, blue: 0.93), Color(red: 0.84, green: 0.94, blue: 0.95)]
        window.contentView = NSHostingView(rootView: LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        backdrop = window
    }

    private static var backdrop: NSPanel?

    private static func argument(_ name: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static let sampleSource = "Так, короче, смотри, у нас Laravel приложение, очередь на RabbitMQ. Надо чтобы воркер, когда падает, ретраил три раза. Нет, подожди, пять раз. Между попытками экспоненциальная задержка с десяти секунд. Файл docker-compose не трогай, там другой человек работает. Тесты на PHPUnit. Логи в Sentry, а не в файл."
    static let sampleDraft = TaskDraft(
        task: "Настрой повторные попытки для воркера очереди: 5 попыток с экспоненциальной задержкой от 10 секунд.",
        context: [.init("Laravel-приложение с очередью на RabbitMQ.")],
        details: [.init("Тесты на PHPUnit."), .init("Логи пиши в Sentry, а не в файл.")],
        limits: [.init("Не трогай docker-compose: там сейчас работает другой человек.")],
        question: nil)
}
