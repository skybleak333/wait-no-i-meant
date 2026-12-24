import Foundation

/// Результат распознавания одного куска речи.
public struct SpeechResult: Sendable, Equatable {
    public var text: String
    /// Двухбуквенный код языка, например `ru`.
    public var language: String?
    public var processingSeconds: Double

    public init(text: String, language: String?, processingSeconds: Double) {
        self.text = text
        self.language = language
        self.processingSeconds = processingSeconds
    }
}

public struct SpeechOptions: Sendable, Equatable {
    /// Жёстко заданный язык или `nil` для автоопределения.
    public var language: String?
    /// Языки, между которыми выбирает автоопределение. Пусто — все поддерживаемые.
    public var candidateLanguages: [String]
    /// Подсказка декодеру: термины и хвост предыдущего текста.
    public var prompt: String
    /// Быстрый черновик для показа на экране: окно кодировщика по длине звука, без повторных попыток.
    public var preview: Bool

    public init(language: String? = nil, candidateLanguages: [String] = [], prompt: String = "", preview: Bool = false) {
        self.language = language
        self.candidateLanguages = candidateLanguages
        self.prompt = prompt
        self.preview = preview
    }
}

public enum SpeechError: LocalizedError, Equatable {
    case modelMissing(String)
    case modelFailedToLoad
    case transcriptionFailed(Int32)
    case cancelled
    case nothingHeard
    case microphoneDenied
    case noInputDevice
    case captureFailed(String)

    public var errorDescription: String? {
        switch self {
        case .modelMissing: String(localized: "Модель распознавания ещё не загружена")
        case .modelFailedToLoad: String(localized: "Не удалось загрузить модель распознавания")
        case .transcriptionFailed: String(localized: "Не удалось распознать речь")
        case .cancelled: String(localized: "Отменено")
        case .nothingHeard: String(localized: "Не расслышал ни слова")
        case .microphoneDenied: String(localized: "Нет доступа к микрофону")
        case .noInputDevice: String(localized: "Микрофон не найден")
        case .captureFailed(let reason): String(localized: "Запись не запустилась: \(reason)")
        }
    }
}

public protocol SpeechEngine: Sendable {
    func load() async throws
    func unload() async
    func detectLanguage(_ samples: [Float], among candidates: [String]) async -> String?
    func transcribe(_ samples: [Float], options: SpeechOptions) async throws -> SpeechResult
    /// Прерывает текущее распознавание.
    func abort()
}

public enum SpeechFormat {
    public static let sampleRate = 16_000
}
