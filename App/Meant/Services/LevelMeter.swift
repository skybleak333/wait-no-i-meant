import Foundation
import Synchronization

/// Громкость последних кусков звука для волны в HUD. Пишет звуковой поток, читает отрисовка.
nonisolated final class LevelMeter: Sendable {
    static let capacity = 48
    private let storage = Mutex<[Float]>(Array(repeating: 0, count: LevelMeter.capacity))

    func push(_ level: Float) {
        storage.withLock { values in
            values.removeFirst()
            values.append(level)
        }
    }

    func reset() { storage.withLock { $0 = Array(repeating: 0, count: Self.capacity) } }

    var values: [Float] { storage.withLock { $0 } }
}
