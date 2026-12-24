import AppKit
import SwiftUI

/// Панель, которая принимает клавиатуру, но не делает Meant активным приложением — как Spotlight.
/// Поэтому после закрытия фокус сам возвращается в поле, где человек был, и вставка идёт туда.
final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class PanelController: NSObject {
    static let shared = PanelController()
    static let width: CGFloat = 660
    static let margin: CGFloat = 72
    /// Окно фиксированного размера и прозрачное: панель внутри прижата к низу и растёт вверх.
    /// Окно не меняет размер вместе с текстом — иначе раскладка и размер окна запускают друг друга по кругу.
    static let windowSize = NSSize(width: width + margin * 2, height: 820)
    private var panel: KeyablePanel?

    private override init() {}

    var isVisible: Bool { panel?.isVisible == true }

    func show() {
        let panel = panel ?? makePanel()
        self.panel = panel
        if !panel.isVisible {
            place(panel)
            panel.alphaValue = 0
            // Приложение фоновое и не активируется, поэтому окно выводим принудительно.
            panel.orderFrontRegardless()
            panel.makeKey()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                panel.animator().alphaValue = 1
            }
        } else {
            panel.makeKey()
        }
    }

    func close(animated: Bool = true) {
        guard let panel, panel.isVisible else { return }
        guard animated else { panel.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.18
            panel.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { panel.orderOut(nil) }
        })
    }

    private func makePanel() -> KeyablePanel {
        let panel = KeyablePanel(contentRect: NSRect(origin: .zero, size: Self.windowSize),
                                 styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.title = "Meant"
        let root = PanelView(controller: .shared, settings: .shared)
            .frame(width: Self.windowSize.width, height: Self.windowSize.height, alignment: .bottom)
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: Self.windowSize)
        panel.contentView = host
        return panel
    }

    /// По центру экрана, где работает человек, над Dock. Панель растёт вверх: низ остаётся на месте.
    private func place(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        let frame = screen.visibleFrame
        panel.setFrame(NSRect(x: frame.midX - Self.windowSize.width / 2, y: frame.minY + 44 - Self.margin,
                              width: Self.windowSize.width, height: Self.windowSize.height), display: false)
    }
}
