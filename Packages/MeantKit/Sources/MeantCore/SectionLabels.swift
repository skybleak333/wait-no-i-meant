import Foundation

/// Заголовки разделов на языке результата.
public struct SectionLabels: Sendable, Equatable {
    public var goal: String
    public var context: String
    public var details: String
    public var limits: String
    public var output: String
    public var done: String
    public var limitsAndOutput: String
    public var task: String
    public var alsoSaid: String = "Also mentioned"

    public static func forLanguage(_ code: String?) -> SectionLabels {
        guard let code else { return english }
        return table[String(code.prefix(2)).lowercased()] ?? english
    }

    public static let english = SectionLabels(
        goal: "Goal", context: "Context", details: "Requirements", limits: "Constraints",
        output: "Output", done: "Done when", limitsAndOutput: "Constraints and format", task: "Task", alsoSaid: "Also mentioned")

    private static let table: [String: SectionLabels] = [
        "en": english,
        "ru": .init(goal: "Цель", context: "Контекст", details: "Требования", limits: "Ограничения",
                    output: "Вид ответа", done: "Готово, когда", limitsAndOutput: "Ограничения и формат", task: "Задача", alsoSaid: "Также сказано"),
        "uk": .init(goal: "Мета", context: "Контекст", details: "Вимоги", limits: "Обмеження",
                    output: "Вигляд відповіді", done: "Готово, коли", limitsAndOutput: "Обмеження та формат", task: "Завдання", alsoSaid: "Також сказано"),
        "de": .init(goal: "Ziel", context: "Kontext", details: "Anforderungen", limits: "Einschränkungen",
                    output: "Ausgabe", done: "Fertig, wenn", limitsAndOutput: "Einschränkungen und Format", task: "Aufgabe", alsoSaid: "Außerdem gesagt"),
        "fr": .init(goal: "Objectif", context: "Contexte", details: "Exigences", limits: "Contraintes",
                    output: "Format de réponse", done: "Terminé quand", limitsAndOutput: "Contraintes et format", task: "Tâche", alsoSaid: "Également mentionné"),
        "es": .init(goal: "Objetivo", context: "Contexto", details: "Requisitos", limits: "Restricciones",
                    output: "Formato de respuesta", done: "Listo cuando", limitsAndOutput: "Restricciones y formato", task: "Tarea", alsoSaid: "También dicho"),
        "it": .init(goal: "Obiettivo", context: "Contesto", details: "Requisiti", limits: "Vincoli",
                    output: "Formato della risposta", done: "Fatto quando", limitsAndOutput: "Vincoli e formato", task: "Compito", alsoSaid: "Detto anche"),
        "pt": .init(goal: "Objetivo", context: "Contexto", details: "Requisitos", limits: "Restrições",
                    output: "Formato da resposta", done: "Pronto quando", limitsAndOutput: "Restrições e formato", task: "Tarefa", alsoSaid: "Também dito"),
        "pl": .init(goal: "Cel", context: "Kontekst", details: "Wymagania", limits: "Ograniczenia",
                    output: "Format odpowiedzi", done: "Gotowe, gdy", limitsAndOutput: "Ograniczenia i format", task: "Zadanie", alsoSaid: "Powiedziano też"),
        "nl": .init(goal: "Doel", context: "Context", details: "Vereisten", limits: "Beperkingen",
                    output: "Uitvoer", done: "Klaar wanneer", limitsAndOutput: "Beperkingen en formaat", task: "Taak", alsoSaid: "Ook gezegd"),
        "tr": .init(goal: "Hedef", context: "Bağlam", details: "Gereksinimler", limits: "Kısıtlar",
                    output: "Yanıt biçimi", done: "Bitti sayılır", limitsAndOutput: "Kısıtlar ve biçim", task: "Görev", alsoSaid: "Ayrıca söylenen"),
        "zh": .init(goal: "目标", context: "背景", details: "要求", limits: "限制",
                    output: "输出形式", done: "完成标准", limitsAndOutput: "限制与格式", task: "任务", alsoSaid: "另外提到"),
        "ja": .init(goal: "目標", context: "背景", details: "要件", limits: "制約",
                    output: "出力形式", done: "完了条件", limitsAndOutput: "制約と形式", task: "タスク", alsoSaid: "その他の発言"),
        "ko": .init(goal: "목표", context: "배경", details: "요구 사항", limits: "제약",
                    output: "출력 형식", done: "완료 조건", limitsAndOutput: "제약 및 형식", task: "작업", alsoSaid: "추가로 언급"),
    ]
}
