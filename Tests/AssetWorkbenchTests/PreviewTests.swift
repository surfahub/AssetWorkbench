import CoreGraphics
import Foundation
import Testing
@testable import AssetWorkbench

private actor ProgressRecorder {
    private(set) var stages: [PreviewStage] = []
    func record(_ stage: PreviewStage) { stages.append(stage) }
}

private actor CancellationGate {
    private var entered = false
    private var waiter: CheckedContinuation<Void, Never>?
    private var release: CheckedContinuation<Void, Never>?

    func pause() async {
        await withCheckedContinuation { continuation in
            release = continuation
            entered = true
            waiter?.resume()
            waiter = nil
        }
    }

    func waitUntilEntered() async {
        if entered { return }
        await withCheckedContinuation { waiter = $0 }
    }

    func resume() {
        release?.resume()
        release = nil
    }
}

private actor ControlledGenerator: PreviewGenerating {
    struct Call {
        let progress: @Sendable (PreviewStage) async -> Void
        let result: CheckedContinuation<DemoPreview, any Error>
    }
    private var calls: [Int: Call] = [:]
    private var waiters: [Int: CheckedContinuation<Void, Never>] = [:]
    private var next = 0

    func generate(progress: @escaping @Sendable (PreviewStage) async -> Void) async throws -> DemoPreview {
        let index = next
        next += 1
        return try await withCheckedThrowingContinuation { continuation in
            calls[index] = Call(progress: progress, result: continuation)
            waiters.removeValue(forKey: index)?.resume()
        }
    }

    func waitForCall(_ index: Int) async {
        if calls[index] != nil { return }
        await withCheckedContinuation { waiters[index] = $0 }
    }

    func report(_ stage: PreviewStage, for index: Int) async {
        await calls[index]?.progress(stage)
    }

    func succeed(_ index: Int, result: DemoPreview) {
        calls.removeValue(forKey: index)?.result.resume(returning: result)
    }

    func fail(_ index: Int) {
        calls.removeValue(forKey: index)?.result.resume(throwing: PreviewFailure.writer)
    }
}

@MainActor
struct PreviewTests {
    private func fixture(seconds: Double) throws -> DemoPreview {
        let context = try #require(CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8,
                                             bytesPerRow: 8, space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 0, green: 0.5, blue: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        return DemoPreview(image: try #require(context.makeImage()), actualSeconds: seconds, audioTrackCount: 0)
    }

    @Test func realSilentClipAndThumbnailAreGeneratedAndCleaned() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("AssetWorkbench-test-\(UUID())")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let generator = SyntheticPreviewGenerator(tempRoot: root)
        let recorder = ProgressRecorder()
        let result = try await generator.generate { await recorder.record($0) }
        #expect(result.image.width == 160)
        #expect(result.image.height == 90)
        #expect(abs(result.actualSeconds - 0.5) < 0.001)
        #expect(result.audioTrackCount == 0)
        #expect(await recorder.stages == [.writing, .extracting])
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
    }

    @Test func realCancellationRemovesOwnedTemporaryDirectory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("AssetWorkbench-test-\(UUID())")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let generator = SyntheticPreviewGenerator(tempRoot: root)
        let gate = CancellationGate()
        let task = Task {
            try await generator.generate { stage in
                if stage == .writing { await gate.pause() }
            }
        }
        await gate.waitUntilEntered()
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).count == 1)
        task.cancel()
        await gate.resume()
        do {
            _ = try await task.value
            Issue.record("Cancelled generation returned an image")
        } catch is CancellationError {
            // Expected: the real generator observed cancellation before encoding.
        } catch {
            Issue.record("Unexpected cancellation error: \(error)")
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
    }

    @Test func selectionABARejectsLateSuccessProgressAndFailure() async throws {
        let generator = ControlledGenerator()
        let model = PreviewModel(generator: generator)
        let a = Asset.examples[0].id
        let b = Asset.examples[3].id
        let first = model.generate(for: a)
        await generator.waitForCall(0)
        let second = model.generate(for: b)
        await generator.waitForCall(1)
        let third = model.generate(for: a)
        await generator.waitForCall(2)
        await generator.succeed(2, result: try fixture(seconds: 3))
        await third.value
        await generator.report(.extracting, for: 0)
        await generator.succeed(0, result: try fixture(seconds: 1))
        await first.value
        await generator.fail(1)
        await second.value
        if case .ready(let result) = model.state {
            #expect(result.actualSeconds == 3)
            #expect(model.selectedID == a)
        } else { Issue.record("Fresh result was overwritten") }
    }

    @Test func cancelAndDeselectRejectLateCompletion() async throws {
        let generator = ControlledGenerator()
        let model = PreviewModel(generator: generator)
        let a = Asset.examples[0].id
        let task = model.generate(for: a)
        await generator.waitForCall(0)
        model.cancel()
        await generator.report(.extracting, for: 0)
        await generator.succeed(0, result: try fixture(seconds: 1))
        await task.value
        if case .cancelled = model.state {} else { Issue.record("Cancelled result became visible") }
        let retry = model.generate(for: a)
        await generator.waitForCall(1)
        model.select(nil)
        await generator.fail(1)
        await retry.value
        if case .idle = model.state {} else { Issue.record("Deselected operation became visible") }
        #expect(model.selectedID == nil)
    }
}
