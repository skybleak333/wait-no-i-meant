import Testing
@testable import MeantCore

@Suite("Термины по звучанию")
struct SpokenTermsTests {
    let vocabulary = ["MCP", "Social Desk", "Laravel", "RabbitMQ", "Docker"]

    @Test(arguments: [
        ("изучи наш мсп сервер", "изучи наш MCP сервер"),
        ("изучи наш эм си пи сервер", "изучи наш MCP сервер"),
        ("зайди в сошел деск и посмотри", "зайди в Social Desk и посмотри"),
        ("зайди в сошиал деск", "зайди в Social Desk"),
        ("приложение на ларавел", "приложение на Laravel"),
        ("собери докер", "собери Docker"),
    ])
    func restoresSpelling(_ heard: String, _ expected: String) {
        #expect(SpokenTerms.restore(in: heard, vocabulary: vocabulary) == expected)
    }

    @Test(arguments: ["он сошел с ума", "деск", "дорога к морю", "мы спим", "docker уже есть", "не трогай экран профиля"])
    func leavesOrdinaryWords(_ text: String) {
        #expect(SpokenTerms.restore(in: text, vocabulary: ["MCP", "Social Desk", "Laravel", "RabbitMQ"]) == text)
    }

    @Test func emptyVocabularyChangesNothing() {
        #expect(SpokenTerms.restore(in: "наш мсп сервер", vocabulary: []) == "наш мсп сервер")
    }
}
