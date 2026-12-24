import Testing
@testable import MeantCore

@Suite("Разбор ответа модели")
struct DraftParserTests {
    @Test func parsesAllSections() {
        let draft = DraftParser.parse("""
        TASK: Сделай экспорт в CSV.
        CONTEXT:
        - Админка на Vue.
        DETAILS:
        1. Колонки: номер, дата.
        2. Разделитель — точка с запятой.
        LIMITS:
        - Не трогай PDF.
        OUTPUT:
        - none
        ASK: Месяц или квартал?
        """)
        #expect(draft.task == "Сделай экспорт в CSV.")
        #expect(draft.context.map(\.text) == ["Админка на Vue."])
        #expect(draft.details.map(\.order) == [1, 2])
        #expect(draft.limits.map(\.text) == ["Не трогай PDF."])
        #expect(draft.output.isEmpty, "заглушка «none» не становится пунктом")
        #expect(draft.question == "Месяц или квартал?")
    }

    @Test func toleratesCutOffStream() {
        let draft = DraftParser.parse("TASK: Поправь опечатку.\nLIM")
        #expect(draft.task == "Поправь опечатку.")
        #expect(draft.limits.isEmpty)
    }

    @Test func treatsHeaderlessAnswerAsTask() {
        #expect(DraftParser.parse("Fix the login bug.").task == "Fix the login bug.")
    }

    @Test func dropsExactDuplicates() {
        let draft = DraftParser.parse("TASK: A\nDETAILS:\n- B\n- B")
        #expect(draft.details.count == 1)
    }
}

@Suite("Сборка текста под платформу")
struct TaskRendererTests {
    let draft = TaskDraft(
        task: "Добавь тёмную тему",
        context: [.init("Проект на Next.js")],
        details: [.init("Переключатель в правом верхнем углу"), .init("Выбор хранить в localStorage")],
        limits: [.init("Не трогай шапку")],
        done: [.init("Все тесты проходят")]
    )

    @Test func goalIsOneLineWithCommand() {
        let text = TaskRenderer.render(draft, for: .claudeGoal, language: "ru")
        #expect(text.hasPrefix("/goal "))
        #expect(!text.contains("\n"))
        #expect(text.contains("Ограничения: не трогай шапку."))
        #expect(text.contains("Готово, когда: все тесты проходят."))
    }

    @Test func codexUsesOfficialHeadings() {
        let text = TaskRenderer.render(draft, for: .codex, language: "en")
        #expect(text.hasPrefix("Goal: Добавь тёмную тему."))
        #expect(text.contains("Context:\n- Проект на Next.js"))
        #expect(text.contains("Constraints:"))
        #expect(text.contains("Done when:"))
    }

    @Test func geminiPutsTaskAfterConstraints() throws {
        let text = TaskRenderer.render(draft, for: .gemini, language: "ru")
        let constraints = try #require(text.range(of: "# Ограничения и формат"))
        let task = try #require(text.range(of: "# Задача"))
        #expect(constraints.lowerBound < task.lowerBound)
    }

    @Test func emptySectionsAreNotPrinted() {
        let text = TaskRenderer.render(TaskDraft(task: "Поправь опечатку в заголовке"), for: .chatGPT, language: "ru")
        #expect(text == "Поправь опечатку в заголовке.")
    }

    @Test func claudeCodeStaysWithinPasteFold() {
        let text = TaskRenderer.render(draft, for: .claudeCode, language: "ru")
        #expect(TextLength.count(text) <= 800)
        #expect(text.split(separator: "\n").count <= 3)
    }

    @Test func orderedStepsStayNumbered() {
        let steps = TaskDraft(task: "Repro", details: [.init("Log in", order: 1), .init("Click export", order: 2)])
        #expect(TaskRenderer.render(steps, for: .universal, language: "en").contains("1. Log in\n2. Click export"))
    }

    @Test func verbatimSectionUsesOutputLanguage() {
        var withLost = draft
        withLost.verbatim = [.init("Может быть, Redis, но я не уверен")]
        #expect(TaskRenderer.render(withLost, for: .universal, language: "ru").contains("Также сказано:\n- Может быть, Redis"))
        #expect(TaskRenderer.render(withLost, for: .claudeGoal, language: "en").contains("Also mentioned: Может быть"))
    }

    @Test func functionWordIsLoweredButNamesAreNot() {
        #expect(TaskRenderer.lowercasedFunctionWord("Не трогай шапку") == "не трогай шапку")
        #expect(TaskRenderer.lowercasedFunctionWord("Олег готовит демо") == "Олег готовит демо")
        #expect(TaskRenderer.lowercasedFunctionWord("Laravel 12 only") == "Laravel 12 only")
    }

    @Test func goalLimitIsFourThousand() {
        #expect(TargetMode.claudeGoal.hardLimit == 4_000)
        #expect(TargetMode.chatGPT.hardLimit == nil)
        #expect(TextLength.count("😀") == 2, "эмодзи считаются с запасом, по UTF-16")
    }
}
