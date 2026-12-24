import AppKit
import MeantCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    static private(set) weak var shared: AppDelegate?
    private var onboarding: NSWindow?
    private let settings = AppSettings.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        // Диагностика: какой режим выбран бы для активного окна. Ничего не записывает и не вставляет.
        if CommandLine.arguments.contains("--print-focus") {
            let snapshot = FocusSnapshot.capture(settings: settings)
            print("app=\(snapshot.bundleID ?? "-") title=\(snapshot.windowTitle ?? "-") mode=\(snapshot.detectedMode.rawValue) reason=\(snapshot.reason)")
            exit(0)
        }
        settings.applyAppearance()
        if let override = Demo.appearanceOverride { NSApp.appearance = override }
        // Та же модель, уже скачанная другим приложением, подключается жёсткой ссылкой без загрузки.
        for spec in ModelCatalog.required where !ModelStore.shared.isReady(spec) { _ = ModelStore.shared.adoptExisting(spec) }
        registerHotkeys()
        if Demo.run() { return }
        if !settings.hasCompletedOnboarding || !Accessibility.isTrusted || !EngineHost.shared.speechReady {
            showOnboarding()
        }
    }

    func registerHotkeys() {
        let controller = DictationController.shared
        var pressedAt: Date?
        HotkeyCenter.shared.register(settings.toggleShortcut, id: HotkeyID.toggle) { phase in
            switch phase {
            case .pressed:
                pressedAt = .now
                controller.toggle()
            case .released:
                // Держали дольше полсекунды — значит, «нажми и говори»: отпустили, запись закончилась.
                if let pressedAt, Date.now.timeIntervalSince(pressedAt) > 0.5, controller.phase == .listening { controller.stop() }
                pressedAt = nil
            }
        }
        HotkeyCenter.shared.register(settings.selectionShortcut, id: HotkeyID.selection) { phase in
            if phase == .pressed { controller.processSelection() }
        }
        HotkeyCenter.shared.watchHold(settings.pushToTalk, onTap: { controller.toggle() }, onStart: {
            if !controller.phase.isBusy { controller.start() }
        }, onStop: {
            if controller.phase == .listening { controller.stop() }
        })
    }

    func showOnboarding() {
        if let onboarding {
            NSApp.activate()
            onboarding.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.title = "Meant"
        window.contentView = NSHostingView(rootView: OnboardingView(settings: settings, models: .shared) { [weak self] in
            self?.settings.hasCompletedOnboarding = true
            self?.onboarding?.close()
            self?.onboarding = nil
        })
        window.center()
        onboarding = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            await EngineHost.shared.shutdown()
            reply()
        }
        // Если выход вызвали из задачи главной очереди, задача выше не начнётся, пока не закончится сам выход, и процесс
        // повиснет навсегда. Таймер живёт в цикле событий, а не в очереди, и сработает в любом случае.
        let timer = Timer(timeInterval: 5, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.reply() } }
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.add(timer, forMode: .modalPanel)
        return .terminateLater
    }

    private var replied = false

    private func reply() {
        guard !replied else { return }
        replied = true
        NSApp.reply(toApplicationShouldTerminate: true)
    }

    /// Выход из любого места: через цикл событий, чтобы `applicationShouldTerminate` мог дождаться выгрузки моделей.
    static func quit() {
        RunLoop.main.perform(inModes: [.common]) { MainActor.assumeIsolated { NSApp.terminate(nil) } }
    }
}
