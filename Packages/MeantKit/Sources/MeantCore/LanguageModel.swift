import Foundation

public struct GenerationOptions: Sendable {
    public var maxTokens: Int = 2_048
    public var temperature: Double = 0
    /// Ограничивает ответ форматом `TaskDraft`. Понимает только llama-server.
    public var grammar: String?

    public init(maxTokens: Int = 2_048, temperature: Double = 0, grammar: String? = nil) {
        self.maxTokens = maxTokens
        self.temperature = temperature
        self.grammar = grammar
    }
}

public struct GenerationStats: Sendable, Equatable {
    public var promptTokens: Int?
    public var cachedTokens: Int?
    public var outputTokens: Int?
    /// Скорость генерации и обработки запроса, если сервис её сообщает (llama-server сообщает).
    public var tokensPerSecond: Double?
    public var promptTokensPerSecond: Double?
    public var draftAccepted: Int?
    public var draftTotal: Int?
}

public enum LanguageModelEvent: Sendable {
    case text(String)
    case finished(GenerationStats)
}

public protocol LanguageModel: Sendable {
    var name: String { get }
    /// Подготовка: запуск локального сервера и загрузка модели. Можно звать заранее, пока человек говорит.
    func prepare() async throws
    func stream(_ messages: [ChatMessage], options: GenerationOptions) -> AsyncThrowingStream<LanguageModelEvent, any Error>
}

public enum LanguageModelError: LocalizedError, Equatable {
    case notConfigured
    case modelMissing
    case serverFailed(String)
    case http(Int, String)
    case emptyAnswer
    case malformedAnswer

    public var errorDescription: String? {
        switch self {
        case .notConfigured: String(localized: "Языковая модель не настроена")
        case .modelMissing: String(localized: "Файл языковой модели не найден")
        case .serverFailed(let reason): String(localized: "Локальная модель не запустилась: \(reason)")
        case .http(let code, let body): String(localized: "Ошибка сервиса \(code): \(body)")
        case .emptyAnswer: String(localized: "Модель вернула пустой ответ")
        case .malformedAnswer: String(localized: "Модель ответила не в том формате")
        }
    }
}

/// Грамматика llama.cpp: ответ обязан начинаться с `TASK:` и состоять только из разделов.
/// Модель физически не может начать с «Конечно, вот код…».
public enum DraftGrammar {
    public static let gbnf = #"""
    root ::= "TASK: " line ( "\n" section )* "\n"?
    section ::= list-header ":" ( "\n" item )+ | "ASK: " line
    list-header ::= "CONTEXT" | "DETAILS" | "LIMITS" | "OUTPUT" | "DONE"
    item ::= ( "- " | [1-9] [0-9]? ". " ) line
    line ::= [^\n\r] [^\n\r]*
    """#
}
