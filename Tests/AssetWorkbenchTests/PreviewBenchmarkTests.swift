import Foundation
import Testing
@testable import AssetWorkbench

/// An opt-in measurement, not a latency threshold or a correctness substitute.
/// Run in isolation to avoid other tests competing for the same media encoder.
struct PreviewBenchmarkTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["ASSET_WORKBENCH_BENCHMARK"] == "1"))
    func syntheticPreviewLatency() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("AssetWorkbench-benchmark-\(UUID())")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }

        let generator = SyntheticPreviewGenerator(tempRoot: root)
        let clock = ContinuousClock()
        let warmups = 1
        let samples = 5
        var measured: [Double] = []

        for index in 0..<(warmups + samples) {
            let start = clock.now
            let thumbnail = try await generator.generate { _ in }
            let elapsed = start.duration(to: clock.now)
            let components = elapsed.components
            let milliseconds = Double(components.seconds) * 1_000 + Double(components.attoseconds) / 1e15

            // Every measurement must still produce the expected result and clean up.
            #expect(thumbnail.image.width == 160)
            #expect(thumbnail.image.height == 90)
            #expect(thumbnail.audioTrackCount == 0)
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
            #expect(milliseconds >= 0)

            if index >= warmups { measured.append(milliseconds) }
            else { print("BENCHMARK warmup_ms=\(format(milliseconds))") }
        }

        let ordered = measured.sorted()
        let median = ordered[samples / 2]
        print("BENCHMARK raw_ms=\(measured.map(format).joined(separator: ","))")
        print("BENCHMARK median_ms=\(format(median)) min_ms=\(format(ordered[0])) max_ms=\(format(ordered[samples - 1]))")
    }

    private func format(_ value: Double) -> String {
        String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
