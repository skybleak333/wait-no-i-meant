import Testing
@testable import MeantCore

@Suite("Сверка двух расшифровок")
struct TranscriptFusionTests {
    /// Словарь для теста: всё, кроме явных обрывков.
    private func merge(_ primary: String, _ secondary: String, unknown: Set<String> = []) -> String {
        TranscriptFusion.merge(primary: primary, secondary: secondary) { !unknown.contains($0) }
    }

    @Test func droppedTermComesBack() {
        #expect(merge("Не трогай докер, они работают.", "не трогай вебхуки и докер они работают") == "Не трогай вебхуки и докер, они работают.")
    }

    @Test func nonWordYieldsToSecondModel() {
        #expect(merge("И да, випхуки не трогай, они работают.", "И да, вебхуки не трогай, они работают.", unknown: ["випхуки"])
                == "И да, вебхуки не трогай, они работают.")
    }

    @Test func latinSpellingWins() {
        #expect(merge("Очередь на рэбите, и всё медленно.", "очередь на RabbitMQ и все медленно") == "Очередь на RabbitMQ, и всё медленно.")
    }

    @Test func primaryKeepsLiveSpeechAndPunctuation() {
        // Whisper на шуме теряет «не» и точки: основа остаётся первой.
        #expect(merge("Имею желание купить дом, но не имею возможности.", "не имею желание не желание купить дом но не имею возможность")
                .contains("купить дом, но не имею возможности."))
    }

    @Test func droppedNegationComesBack() {
        #expect(merge("Этот файл менять, там чужой код.", "этот файл не менять там чужой код") == "Этот файл не менять, там чужой код.")
    }

    @Test func unrelatedTextIsIgnored() {
        #expect(merge("Поправь опечатку в заголовке.", "Продолжение следует спасибо за просмотр") == "Поправь опечатку в заголовке.")
    }

    @Test func mixedSpeechComesFromSecondModel() {
        let heard = "В нашем pipeline the build step fails on macOS, надо выяснить почему."
        #expect(merge("В нашем пипелайн зе билд степ фейл он мак ос, надо выяснить почему.", heard) == heard)
    }

    @Test func emptySidesFallBack() {
        #expect(merge("", "текст") == "текст")
        #expect(merge("Текст.", "") == "Текст.")
    }
}
