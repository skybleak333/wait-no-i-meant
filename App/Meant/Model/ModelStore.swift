import Foundation
import MeantCore
import Observation

/// Где лежат модели и как их получить: скачать, проверить, удалить или взять уже скачанную другим приложением.
@Observable
final class ModelStore {
    enum Status: Equatable {
        case ready
        case missing
        case downloading(Double)
        case failed(String)
    }

    static let shared = ModelStore()

    let directory: URL
    private(set) var statuses: [String: Status] = [:]
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]

    private init() {
        directory = URL.applicationSupportDirectory.appending(path: "Meant/Models", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        refresh()
    }

    func url(for spec: ModelSpec) -> URL { directory.appending(path: spec.fileName) }

    func status(_ spec: ModelSpec) -> Status { statuses[spec.id] ?? .missing }

    func isReady(_ spec: ModelSpec) -> Bool { status(spec) == .ready }

    func refresh() {
        for spec in ModelCatalog.required + ModelCatalog.languageModels {
            if case .downloading = statuses[spec.id] { continue }
            let exists = (try? url(for: spec).resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) == spec.bytes } ?? false
            statuses[spec.id] = exists ? .ready : .missing
        }
    }

    var freeBytes: Int64 {
        let values = try? directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage ?? 0
    }

    /// Та же модель уже скачана другим приложением (например, Whisper у другой диктовки) —
    /// жёсткая ссылка не занимает места на диске.
    func adoptExisting(_ spec: ModelSpec) -> Bool {
        let candidates = [
            URL.applicationSupportDirectory.appending(path: "Fluent/Models/\(spec.fileName)"),
            URL.homeDirectory.appending(path: ".cache/whisper.cpp/\(spec.fileName)"),
            URL.applicationSupportDirectory.appending(path: "com.prakashjoshipax.VoiceInk/WhisperModels/\(spec.fileName)"),
        ]
        for candidate in candidates {
            guard let size = try? candidate.resourceValues(forKeys: [.fileSizeKey]).fileSize, Int64(size) == spec.bytes else { continue }
            try? FileManager.default.removeItem(at: url(for: spec))
            if (try? FileManager.default.linkItem(at: candidate, to: url(for: spec))) != nil {
                refresh()
                return true
            }
        }
        return false
    }

    func download(_ spec: ModelSpec) {
        guard tasks[spec.id] == nil else { return }
        if adoptExisting(spec) { return }
        guard freeBytes > spec.bytes + 300_000_000 else {
            statuses[spec.id] = .failed("Не хватает места: нужно \(Self.format(spec.bytes + 300_000_000)), свободно \(Self.format(freeBytes))")
            return
        }
        statuses[spec.id] = .downloading(0)
        tasks[spec.id] = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.fetch(spec)
                self.statuses[spec.id] = .ready
            } catch is CancellationError {
                self.statuses[spec.id] = .missing
            } catch {
                self.statuses[spec.id] = .failed(error.localizedDescription)
            }
            self.tasks[spec.id] = nil
        }
    }

    func cancel(_ spec: ModelSpec) {
        tasks[spec.id]?.cancel()
    }

    func delete(_ spec: ModelSpec) {
        try? FileManager.default.removeItem(at: url(for: spec))
        try? FileManager.default.removeItem(at: partialURL(for: spec))
        refresh()
    }

    private func fetch(_ spec: ModelSpec) async throws {
        let partial = partialURL(for: spec)
        let id = spec.id
        try await ResumableDownload(url: spec.url, partial: partial, expected: spec.bytes) { [weak self] value in
            Task { @MainActor in
                guard let self, case .downloading = self.statuses[id] else { return }
                self.statuses[id] = .downloading(value)
            }
        }.run()
        if let expected = spec.sha256, try await ResumableDownload.sha256(of: partial) != expected {
            try? FileManager.default.removeItem(at: partial)
            throw NSError(domain: "Meant", code: 1, userInfo: [NSLocalizedDescriptionKey: "Файл повреждён: контрольная сумма не совпала"])
        }
        try? FileManager.default.removeItem(at: url(for: spec))
        try FileManager.default.moveItem(at: partial, to: url(for: spec))
    }

    /// Недокачанная часть: остаётся после отмены и обрыва, следующая загрузка продолжит с неё.
    private func partialURL(for spec: ModelSpec) -> URL { url(for: spec).appendingPathExtension("part") }

    static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
