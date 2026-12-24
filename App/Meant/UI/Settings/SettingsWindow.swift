import AppKit
import SwiftUI

/// Окно настроек. Своё окно вместо сцены Settings: у приложения без Dock сцена открывается ненадёжно.
final class SettingsWindow {
    static let shared = SettingsWindow()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 560),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = "Настройки Meant"
            window.isReleasedWhenClosed = false
            window.toolbarStyle = .unified
            window.contentView = NSHostingView(rootView: SettingsView(settings: .shared, models: .shared, history: .shared))
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
