import Foundation
import Synchronization
import Testing
@testable import MeantCore

/// Сервер-заглушка: обрывает первые ответы на середине, умеет продолжать с места.
private final class FlakyServer: URLProtocol, @unchecked Sendable {
    static let payload = Data((0..<400_000).map { UInt8(truncatingIfNeeded: $0 &* 31) })
    struct Script { var cuts: [Int]; var ranges: [String?] = []; var supportsRange = true }
    static let script = Mutex(Script(cuts: []))

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let range = request.value(forHTTPHeaderField: "Range")
        let (cut, supportsRange) = Self.script.withLock { script -> (Int?, Bool) in
            script.ranges.append(range)
            return (script.cuts.isEmpty ? nil : script.cuts.removeFirst(), script.supportsRange)
        }
        let start = supportsRange ? range.flatMap { Int($0.dropFirst("bytes=".count).dropLast()) } ?? 0 : 0
        let response = HTTPURLResponse(url: request.url!, statusCode: start > 0 ? 206 : 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        let end = min(Self.payload.count, start + (cut ?? Self.payload.count))
        client?.urlProtocol(self, didLoad: Self.payload[start..<end])
        if end < Self.payload.count {
            // Пауза: обрыв сразу вслед за данными URLSession склеивает и данные теряет, в сети так не бывает.
            Thread.sleep(forTimeInterval: 0.1)
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
    }
}

@Suite("Загрузка моделей", .serialized)
struct ResumableDownloadTests {
    private func run(cuts: [Int], supportsRange: Bool = true, existing: Int = 0) async throws -> (Data, [String?]) {
        FlakyServer.script.withLock { $0 = .init(cuts: cuts, supportsRange: supportsRange) }
        let file = FileManager.default.temporaryDirectory.appending(path: "meant-download-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        if existing > 0 { try FlakyServer.payload.prefix(existing).write(to: file) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FlakyServer.self]
        try await ResumableDownload(url: URL(string: "https://example.com/model.gguf")!, partial: file,
                                    expected: Int64(FlakyServer.payload.count), configuration: configuration)
            .run(attempts: 2, pause: .milliseconds(5))
        return (try Data(contentsOf: file), FlakyServer.script.withLock { $0.ranges })
    }

    @Test func continuesAfterDrops() async throws {
        let (data, ranges) = try await run(cuts: [150_000, 100_000])
        #expect(data == FlakyServer.payload)
        #expect(ranges == [nil, "bytes=150000-", "bytes=250000-"])
    }

    @Test func picksUpPartialFileFromLastLaunch() async throws {
        let (data, ranges) = try await run(cuts: [], existing: 120_000)
        #expect(data == FlakyServer.payload)
        #expect(ranges == ["bytes=120000-"])
    }

    @Test func serverWithoutRangesStartsOver() async throws {
        let (data, _) = try await run(cuts: [], supportsRange: false, existing: 120_000)
        #expect(data == FlakyServer.payload)
    }

    @Test func givesUpWhenNothingArrives() async throws {
        await #expect(throws: (any Error).self) { try await run(cuts: [0, 0, 0, 0]) }
    }

    @Test func checksumMatchesKnownValue() async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "meant-sha-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("abc".utf8).write(to: file)
        #expect(try await ResumableDownload.sha256(of: file) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
}
