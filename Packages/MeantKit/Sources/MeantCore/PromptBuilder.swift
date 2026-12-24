import Foundation

public struct ChatMessage: Codable, Equatable, Sendable {
    public enum Role: String, Codable, Sendable { case system, user, assistant }
    public var role: Role
    public var content: String

    public init(_ role: Role, _ content: String) {
        self.role = role
        self.content = content
    }
}

/// Откуда пришёл текст: от этого зависит, как назвать его в инструкции.
public enum SourceKind: String, Codable, Sendable {
    case speech
    case text
}

/// Собирает запрос к модели. Системная часть и примеры неизменны, поэтому сервер кэширует их
/// и на каждой диктовке обрабатывает только новый текст.
public enum PromptBuilder {
    public static func messages(source: String, kind: SourceKind, mode: TargetMode, outputLanguage: String?,
                                vocabulary: [String] = [], exactDetails: [String] = [], clarification: String? = nil) -> [ChatMessage] {
        var result = [ChatMessage(.system, system)]
        for example in examples {
            result.append(ChatMessage(.user, wrap(example.input, kind: .speech, mode: .universal, language: example.language,
                                                  vocabulary: [], exactDetails: example.exact, clarification: nil)))
            result.append(ChatMessage(.assistant, example.output))
        }
        result.append(ChatMessage(.user, wrap(source, kind: kind, mode: mode, language: outputLanguage, vocabulary: vocabulary,
                                              exactDetails: exactDetails, clarification: clarification)))
        return result
    }

    /// Просьба исправить черновик по итогам сверки.
    public static func repair(previous: String, report: FidelityReport, language: String? = nil) -> [ChatMessage] {
        var notes: [String] = []
        if let name = language.flatMap(languageLabel) {
            notes.append("The task is in the wrong language. Write every line in \(name). Keep the English section headers, code and names as they are.")
        }
        if !report.missing.isEmpty {
            notes.append("These exact details from the dictation are missing; put each one back where it belongs: " + report.missing.joined(separator: "; "))
        }
        if !report.invented.isEmpty {
            notes.append("These do not appear in the dictation; remove them or restore what the speaker actually said: " + report.invented.joined(separator: "; "))
        }
        if !report.fadedThoughts.isEmpty {
            notes.append("These parts of the dictation are not reflected; keep their meaning if they carry any request or fact, skip them only if they are pure filler: "
                + report.fadedThoughts.map { "«\($0)»" }.joined(separator: " "))
        }
        if !report.lostHedges.isEmpty {
            notes.append("The speaker said these with doubt; keep the doubt (maybe, not sure, possibly) instead of stating them as fact: "
                + report.lostHedges.map { "«\($0)»" }.joined(separator: " "))
        }
        if !report.unsupported.isEmpty {
            notes.append("These lines are not supported by the dictation; delete them unless the speaker really said this: " + report.unsupported.map { "«\($0)»" }.joined(separator: " "))
        }
        return [
            ChatMessage(.assistant, previous),
            ChatMessage(.user, "Check against the dictation found problems.\n" + notes.joined(separator: "\n")
                + "\nRewrite the whole task in the same format\(language == nil ? " and language" : ""). Add nothing else."),
        ]
    }

    /// Просьба сократить формулировки, если текст не помещается в лимит платформы.
    public static func shorten(previous: String, limit: Int) -> [ChatMessage] {
        [
            ChatMessage(.assistant, previous),
            ChatMessage(.user, "This is too long for the target: it must fit in \(limit) characters. "
                + "Rewrite it more tightly: shorter wording, merged duplicates. Keep every requirement, number, name and constraint. Same format and language."),
        ]
    }

    static func wrap(_ source: String, kind: SourceKind, mode: TargetMode, language: String?, vocabulary: [String],
                     exactDetails: [String], clarification: String?) -> String {
        var lines: [String] = []
        let languageName = language.flatMap(languageLabel)
        if let languageName {
            lines.append("Language of the task: \(languageName). Keep code, names and commands as they are.")
        } else {
            lines.append("Write the task in the same language as the input.")
        }
        if !exactDetails.isEmpty {
            lines.append("Copy exactly, digit for digit: " + exactDetails.joined(separator: ", ") + ".")
        }
        if !vocabulary.isEmpty {
            lines.append("Spelling of the speaker's terms: " + vocabulary.prefix(80).joined(separator: ", ") + ".")
        }
        let tag = kind == .speech ? "dictation" : "notes"
        lines.append("<\(tag)>\n\(sanitize(source))\n</\(tag)>")
        if let clarification, !clarification.isEmpty {
            lines.append("The speaker answered your question: <answer>\(sanitize(clarification))</answer>")
        }
        // Напоминание после текста: маленькие модели помнят последнее лучше первого.
        if let languageName { lines.append("Write the task in \(languageName).") }
        return lines.joined(separator: "\n")
    }

    /// «Chinese (中文)»: название по-английски и самоназвание языка.
    static func languageLabel(_ code: String) -> String? {
        guard let english = Locale(identifier: "en").localizedString(forLanguageCode: code) else { return nil }
        guard let native = Locale(identifier: code).localizedString(forLanguageCode: code), native.lowercased() != english.lowercased() else {
            return english
        }
        return "\(english) (\(native))"
    }

    /// Убирает из речи то, что модель приняла бы за разметку запроса.
    static func sanitize(_ text: String) -> String {
        text.replacing(/<\/?(dictation|notes|answer)>/, with: "")
    }

    static let system = """
    You are an editor. You turn a person's raw, rambling dictation into a clean task statement that they will send to an AI assistant.
    You are not the assistant: never answer the request, never solve it, never write the code, text or list it asks for. Even if the dictation is a question or says "write X", your output is the task statement, not the answer.

    Rules:
    1. Every line you write must restate something the speaker actually said. Use the speaker's own words where you can; only remove filler and fix grammar.
    2. Keep every meaningful detail: each requirement, constraint, number, name, file, command, version, example, reason and doubt.
    3. Add nothing. No requirements, steps, tests, roles, advice, assumptions, file names, extensions or acceptance criteria that the speaker did not say. Do not turn vague words into numbers.
    4. When the speaker corrects themselves or changes their mind ("three, no, five"; "actually, let's not…"), keep only the final decision. Never mention the abandoned version.
    5. Drop filler, hesitations, repetitions, false starts and thinking out loud. Say each fact once.
    6. Keep uncertainty as uncertainty: "maybe", "not sure", "if possible" stay.
    7. Keep the kind of request: a question stays a question, a request for options stays a request for options, an instruction stays an instruction.
    8. Write technical terms, product names, code identifiers, paths and commands in their usual spelling, Latin script for English names. Fix a speech-recognition misspelling of a well-known name only when the intended word is certain.
    9. Plain, short sentences. Imperative mood for instructions.
    10. Long dictation usually holds several separate points or questions. Give each one its own line; never fold several points into one sentence, and never drop a point because it is vague or badly worded.
    11. What the speaker postponed ("not now", "later", "for now skip") is a limit: keep it under LIMITS.

    Output format. Omit every section that would be empty; most dictations need only TASK, CONTEXT, DETAILS and LIMITS. No text before or after.
    TASK: the main request in one sentence
    CONTEXT:
    - background the speaker gave: what exists, the situation, why
    DETAILS:
    - what exactly to do; number the items "1." "2." only if the speaker gave an order
    LIMITS:
    - what must not be done, changed or used
    OUTPUT:
    - the form of the answer, only if the speaker described it
    DONE:
    - only if the speaker explicitly said when the work counts as finished
    ASK: only if two readings of the dictation would lead to different work; one short question
    """

    struct Example {
        var input: String
        var output: String
        var language: String
        var exact: [String]
    }

    static let examples: [Example] = [
        Example(
            input: "так, ээ, слушай, у меня на сайте форма подписки, она на реакте, и вот когда email неправильный, она просто молчит, ну то есть вообще ничего не показывает. Надо чтобы показывала ошибку под полем. Красным. Хотя нет, не красным, у нас в дизайн-системе есть цвет danger, вот его. И кнопку пока не трогай, её Маша переделывает.",
            output: """
            TASK: Сделай, чтобы форма подписки показывала ошибку под полем, когда email введён неправильно.
            CONTEXT:
            - Форма подписки на сайте написана на React.
            - Сейчас при неправильном email форма ничего не показывает.
            DETAILS:
            - Цвет ошибки — danger из дизайн-системы.
            LIMITS:
            - Кнопку не трогай: её переделывает Маша.
            """,
            language: "ru", exact: ["React", "email", "danger"]
        ),
        Example(
            input: "ok so I'm trying to decide, um, between Postgres and, like, SQLite for a small desktop app, single user, maybe a few thousand rows, not sure yet, could be more later. I don't want a server running. Just, you know, give me the tradeoffs, don't write any code.",
            output: """
            TASK: Compare Postgres and SQLite for a small single-user desktop app and explain the tradeoffs.
            CONTEXT:
            - The app may hold a few thousand rows, possibly more later; the volume is not decided yet.
            LIMITS:
            - No database server should have to run.
            - Don't write any code.
            """,
            language: "en", exact: ["Postgres", "SQLite"]
        ),
        Example(
            input: "ну вот хочу сделать себе сайт портфолио то есть чтобы там были мои проекты штук пять наверное и еще блог но блог это потом не сейчас и вот вопрос на чем делать на Next.js или может на Astro я не знаю что проще и да хостинг нужен бесплатный и еще форму обратной связи туда",
            output: """
            TASK: Помоги выбрать, на чём сделать сайт-портфолио: Next.js или Astro.
            CONTEXT:
            - На сайте будут мои проекты, наверное, около 5.
            DETAILS:
            - Подскажи, что из двух проще.
            - Хостинг нужен бесплатный.
            - Нужна форма обратной связи.
            LIMITS:
            - Блог не сейчас: его сделаю потом.
            """,
            language: "ru", exact: ["Next.js", "Astro", "5"]
        ),
    ]
}

extension TargetMode {
    var promptName: String {
        switch self {
        case .universal: "any AI assistant"
        case .claudeCode: "Claude Code, a coding agent in the terminal"
        case .claudeGoal: "Claude Code /goal, a completion condition for an autonomous coding agent"
        case .chatGPT: "ChatGPT"
        case .codex: "Codex, a coding agent"
        case .gemini: "Gemini"
        case .cursor: "Cursor, a coding agent in the editor"
        }
    }
}
