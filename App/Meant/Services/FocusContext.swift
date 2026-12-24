import AppKit
import ApplicationServices
import Darwin
import MeantCore

/// Что было на экране в момент нажатия: куда вставлять и под какую систему писать.
struct FocusSnapshot {
    var application: NSRunningApplication?
    var bundleID: String?
    var appName: String
    var windowTitle: String?
    var detectedMode: TargetMode
    var reason: String

    static func capture(settings: AppSettings) -> FocusSnapshot {
        let application = NSWorkspace.shared.frontmostApplication
        let bundleID = application?.bundleIdentifier
        let title = application.flatMap { Accessibility.focusedWindowTitle(pid: $0.processIdentifier) }
        let (mode, reason) = ModeDetector.detect(bundleID: bundleID, title: title, pins: settings.appModePins)
        return FocusSnapshot(application: application, bundleID: bundleID, appName: application?.localizedName ?? "",
                             windowTitle: title, detectedMode: mode, reason: reason)
    }
}

/// Определение системы по активному приложению. Таблица идентификаторов — `docs/research/03-prompting-guides.md`, раздел 8.
enum ModeDetector {
    static let terminals: Set<String> = [
        "com.apple.Terminal", "com.mitchellh.ghostty", "com.googlecode.iterm2", "dev.warp.Warp-Stable",
        "com.github.wez.wezterm", "org.alacritty", "net.kovidgoyal.kitty",
    ]
    static let browsers: Set<String> = [
        "com.apple.Safari", "com.google.Chrome", "ru.yandex.desktop.yandex-browser", "company.thebrowser.Browser",
        "company.thebrowser.dia", "org.mozilla.firefox", "app.zen-browser.zen", "com.microsoft.edgemac", "com.brave.Browser",
        "com.operasoftware.Opera", "com.vivaldi.Vivaldi", "com.kagi.kagimacOS", "ai.perplexity.comet",
    ]
    static let apps: [String: TargetMode] = [
        "com.openai.codex": .chatGPT, "com.openai.chat": .chatGPT, "com.google.GeminiMacOS": .gemini,
        "com.todesktop.230313mzl4w4u92": .cursor, "com.exafunction.windsurf": .cursor,
        "com.anthropic.claudefordesktop": .universal,
    ]

    static func detect(bundleID: String?, title: String?, pins: [String: TargetMode]) -> (TargetMode, String) {
        guard let bundleID else { return (.universal, "приложение не определено") }
        if let pinned = pins[bundleID] { return (pinned, "закреплено в настройках") }
        let lowerTitle = title?.lowercased() ?? ""
        if terminals.contains(bundleID) {
            if lowerTitle.contains("claude") || lowerTitle.hasPrefix("✳") { return (.claudeCode, "в терминале Claude Code") }
            if lowerTitle.contains("codex") { return (.codex, "в терминале Codex") }
            if lowerTitle.contains("gemini") { return (.gemini, "в терминале Gemini CLI") }
            let running = RunningTools.names()
            if running.contains("claude") { return (.claudeCode, "запущен Claude Code") }
            if running.contains("codex") { return (.codex, "запущен Codex") }
            if running.contains("gemini") { return (.gemini, "запущен Gemini CLI") }
            return (.universal, "терминал")
        }
        if browsers.contains(bundleID) {
            if lowerTitle.contains("chatgpt") { return (.chatGPT, "вкладка ChatGPT") }
            if lowerTitle.contains("gemini") || lowerTitle.contains("ai studio") { return (.gemini, "вкладка Gemini") }
            if lowerTitle.contains("codex") { return (.codex, "вкладка Codex") }
            if lowerTitle.contains("cursor") { return (.cursor, "вкладка Cursor") }
            return (.universal, "браузер")
        }
        if let mode = apps[bundleID] { return (mode, "приложение") }
        if bundleID.lowercased().hasPrefix("com.jetbrains.") || bundleID == "com.microsoft.VSCode" || bundleID.hasPrefix("dev.zed.") {
            if lowerTitle.contains("claude") { return (.claudeCode, "редактор с Claude Code") }
            return (.universal, "редактор")
        }
        return (.universal, "обычное приложение")
    }
}

/// Имена запущенных процессов текущего пользователя: нужен только факт, что работает `claude` или `codex`.
enum RunningTools {
    static func names() -> Set<String> {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) * 2)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var result = Set<String>()
        var buffer = [CChar](repeating: 0, count: 256)
        for pid in pids.prefix(Int(filled)) where pid > 0 {
            if proc_name(pid, &buffer, UInt32(buffer.count)) > 0 { result.insert(String(cString: buffer)) }
        }
        // ChatGPT.app держит свои процессы codex без терминала — их не считаем.
        return result
    }
}

enum Accessibility {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        let key = "AXTrustedCheckOptionPrompt"
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func focusedWindowTitle(pid: pid_t) -> String? {
        let app = AXUIElementCreateApplication(pid)
        var window: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &window) == .success, let window else { return nil }
        var title: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window as! AXUIElement, kAXTitleAttribute as CFString, &title) == .success else { return nil }
        return title as? String
    }

    /// Выделенный текст в активном поле, если приложение его отдаёт.
    static func selectedText() -> String? {
        let system = AXUIElementCreateSystemWide()
        var element: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &element) == .success, let element else { return nil }
        var selection: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element as! AXUIElement, kAXSelectedTextAttribute as CFString, &selection) == .success else { return nil }
        return (selection as? String).flatMap { $0.isEmpty ? nil : $0 }
    }
}
