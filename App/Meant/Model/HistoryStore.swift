import Foundation
import MeantCore
import Observation

struct HistoryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var source: String
    var sourceKind: SourceKind
    var result: String
    var mode: TargetMode
    var appName: String
    var seconds: Double
}

/// Последние результаты. Хранятся только на этом Mac, в папке приложения.
@Observable
final class HistoryStore {
    static let shared = HistoryStore()
    private(set) var items: [HistoryItem] = []
    @ObservationIgnored private let file = URL.applicationSupportDirectory.appending(path: "Meant/history.json")
    private let limit = 50

    private init() {
        items = (try? JSONDecoder().decode([HistoryItem].self, from: Data(contentsOf: file))) ?? []
    }

    func add(_ item: HistoryItem) {
        guard AppSettings.shared.keepHistory else { return }
        items.insert(item, at: 0)
        if items.count > limit { items.removeLast(items.count - limit) }
        save()
    }

    func clear() {
        items.removeAll()
        save()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(items).write(to: file, options: [.atomic, .completeFileProtection])
    }
}
