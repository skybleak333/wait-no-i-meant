import AppKit
import MeantCore
import Observation

enum AfterDictation: String, CaseIterable, Identifiable, Codable {
    case review, insert
    var id: String { rawValue }
    var title: String {
        switch self {
        case .review: "Показать в панели: поправить и вставить"
        case .insert: "Вставить сразу"
        }
    }
}

enum ProviderKind: String, CaseIterable, Identifiable, Codable {
    case local, openAICompatible, anthropic
    var id: String { rawValue }
    var title: String {
        switch self {
        case .local: "На этом Mac"
        case .openAICompatible: "Свой сервер (OpenAI API)"
        case .anthropic: "Anthropic API"
        }
    }
}

enum AppearanceChoice: String, CaseIterable, Identifiable, Codable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "Как в системе"
        case .light: "Светлое"
        case .dark: "Тёмное"
        }
    }

    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

/// Настройки приложения. Хранятся в UserDefaults, ключи API — в связке ключей.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    @ObservationIgnored private let defaults = UserDefaults.standard

    var autoDetectMode: Bool { didSet { save(autoDetectMode, "autoDetectMode") } }
    var manualMode: TargetMode { didSet { save(manualMode.rawValue, "manualMode") } }
    var appModePins: [String: TargetMode] { didSet { save(appModePins.mapValues(\.rawValue), "appModePins") } }
    /// `nil` — язык речи.
    var outputLanguage: String? { didSet { save(outputLanguage, "outputLanguage") } }
    /// `nil` — определять автоматически.
    var speechLanguage: String? { didSet { save(speechLanguage, "speechLanguage") } }
    var candidateLanguages: [String] { didSet { save(candidateLanguages, "candidateLanguages") } }
    var afterDictation: AfterDictation { didSet { save(afterDictation.rawValue, "afterDictation") } }
    /// Язык прошлой диктовки: с него начинается живой текст, пока язык новой речи ещё не определён.
    var lastSpeechLanguage: String? { didSet { save(lastSpeechLanguage, "lastSpeechLanguage") } }
    /// Русскую речь сверяют GigaAM-v4 и Whisper; выключено — всё распознаёт Whisper.
    var useGigaAM: Bool { didSet { save(useGigaAM, "useGigaAM") } }
    var rewriteEnabled: Bool { didSet { save(rewriteEnabled, "rewriteEnabled") } }
    var toggleShortcut: Shortcut { didSet { saveCodable(toggleShortcut, "toggleShortcut") } }
    var selectionShortcut: Shortcut { didSet { saveCodable(selectionShortcut, "selectionShortcut") } }
    var pushToTalk: PushToTalkKey { didSet { save(pushToTalk.rawValue, "pushToTalk") } }
    var soundsEnabled: Bool { didSet { save(soundsEnabled, "soundsEnabled") } }
    var keepHistory: Bool { didSet { save(keepHistory, "keepHistory") } }
    var vocabulary: [String] { didSet { save(vocabulary, "vocabulary") } }
    var provider: ProviderKind { didSet { save(provider.rawValue, "provider") } }
    var localModelID: String { didSet { save(localModelID, "localModelID") } }
    var remoteBaseURL: String { didSet { save(remoteBaseURL, "remoteBaseURL") } }
    var remoteModel: String { didSet { save(remoteModel, "remoteModel") } }
    var anthropicModel: String { didSet { save(anthropicModel, "anthropicModel") } }
    var idleUnloadMinutes: Int { didSet { save(idleUnloadMinutes, "idleUnloadMinutes") } }
    var inputDeviceID: String? { didSet { save(inputDeviceID, "inputDeviceID") } }
    var appearance: AppearanceChoice { didSet { save(appearance.rawValue, "appearance"); applyAppearance() } }
    var hasCompletedOnboarding: Bool { didSet { save(hasCompletedOnboarding, "hasCompletedOnboarding") } }

    private init() {
        let d = UserDefaults.standard
        autoDetectMode = d.object(forKey: "autoDetectMode") as? Bool ?? true
        manualMode = d.string(forKey: "manualMode").flatMap(TargetMode.init(rawValue:)) ?? .universal
        appModePins = (d.dictionary(forKey: "appModePins") as? [String: String] ?? [:]).compactMapValues(TargetMode.init(rawValue:))
        outputLanguage = d.string(forKey: "outputLanguage")
        speechLanguage = d.string(forKey: "speechLanguage")
        // По умолчанию все языки Whisper: системный список бывает из одного английского, и тогда русская речь
        // принудительно «распознаётся» переводом на английский.
        candidateLanguages = d.stringArray(forKey: "candidateLanguages") ?? []
        afterDictation = d.string(forKey: "afterDictation").flatMap(AfterDictation.init(rawValue:)) ?? .review
        lastSpeechLanguage = d.string(forKey: "lastSpeechLanguage")
        useGigaAM = d.object(forKey: "useGigaAM") as? Bool ?? true
        rewriteEnabled = d.object(forKey: "rewriteEnabled") as? Bool ?? true
        toggleShortcut = Self.load("toggleShortcut") ?? .toggleDefault
        selectionShortcut = Self.load("selectionShortcut") ?? .selectionDefault
        pushToTalk = d.string(forKey: "pushToTalk").flatMap(PushToTalkKey.init(rawValue:)) ?? .rightOption
        soundsEnabled = d.object(forKey: "soundsEnabled") as? Bool ?? true
        keepHistory = d.object(forKey: "keepHistory") as? Bool ?? true
        vocabulary = d.stringArray(forKey: "vocabulary") ?? []
        provider = d.string(forKey: "provider").flatMap(ProviderKind.init(rawValue:)) ?? .local
        localModelID = d.string(forKey: "localModelID") ?? ModelCatalog.defaultLanguageModel.id
        remoteBaseURL = d.string(forKey: "remoteBaseURL") ?? "http://127.0.0.1:11434/v1/"
        remoteModel = d.string(forKey: "remoteModel") ?? ""
        anthropicModel = d.string(forKey: "anthropicModel") ?? "claude-haiku-5-5"
        idleUnloadMinutes = d.object(forKey: "idleUnloadMinutes") as? Int ?? 10
        inputDeviceID = d.string(forKey: "inputDeviceID")
        appearance = d.string(forKey: "appearance").flatMap(AppearanceChoice.init(rawValue:)) ?? .system
        hasCompletedOnboarding = d.bool(forKey: "hasCompletedOnboarding")
    }

    func applyAppearance() {
        NSApp?.appearance = appearance.appearance
    }

    private func save(_ value: Any?, _ key: String) {
        if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    private func saveCodable<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load<T: Decodable>(_ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}

/// Ключи API в связке ключей macOS.
enum Keychain {
    static func read(_ account: String) -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.meant.mac",
                                    kSecAttrAccount as String: account, kSecReturnData as String: true]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func write(_ value: String, _ account: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.meant.mac",
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var attributes = query
        attributes[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(attributes as CFDictionary, nil)
    }
}
