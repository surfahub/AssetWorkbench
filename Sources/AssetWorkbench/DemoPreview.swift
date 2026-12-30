import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation
import os

enum PreviewInstrumentation {
    static let signposter = OSSignposter(subsystem: "com.surfahub.AssetWorkbench", category: "Preview")
}

enum PreviewStage: String, Sendable {
    case writing = "Generating silent demo clip"
    case extracting = "Extracting a thumbnail"
}

struct DemoPreview: Sendable {
    let image: CGImage
    let actualSeconds: Double
    let audioTrackCount: Int
}

protocol PreviewGenerating: Sendable {
    func generate(progress: @escaping @Sendable (PreviewStage) async -> Void) async throws -> DemoPreview
}

enum PreviewFailure: LocalizedError {
    case busy, writer, buffer, timeout, unexpectedAudio

    var errorDescription: String? {
        switch self {
        case .busy: "A previous demo preview is finishing. Try again."
        case .writer: "Could not encode the synthetic video."
        case .buffer: "Could not allocate a demo frame."
        case .timeout: "The video encoder did not accept frames in time."
        case .unexpectedAudio: "The generated clip unexpectedly contains audio."
        }
    }
}

/// Only generates its own fixed synthetic video; never accepts a media URL.
actor SyntheticPreviewGenerator: PreviewGenerating {
    private let tempRoot: URL
    private var busy = false

    init(tempRoot: URL = FileManager.default.temporaryDirectory) {
        self.tempRoot = tempRoot
    }

    func generate(progress: @escaping @Sendable (PreviewStage) async -> Void) async throws -> DemoPreview {
        try Task.checkCancellation()
        guard !busy else { throw PreviewFailure.busy }
        busy = true
        defer { busy = false }
        let signposter = PreviewInstrumentation.signposter
        let interval = signposter.beginInterval("Preview Pipeline", id: signposter.makeSignpostID())
        defer { signposter.endInterval("Preview Pipeline", interval) }
        let folder = tempRoot.appendingPathComponent("AssetWorkbench-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer {
            // Never delete the caller's root or an existing file.
            try? FileManager.default.removeItem(at: folder)
        }
        let url = folder.appendingPathComponent("Synthetic.mov")
        await progress(.writing)
        try Task.checkCancellation()
        try await writeClip(to: url)
        try Task.checkCancellation()

        await progress(.extracting)
        try Task.checkCancellation()
        return try await extractThumbnail(from: url)
    }

    private func extractThumbnail(from url: URL) async throws -> DemoPreview {
        let signposter = PreviewInstrumentation.signposter
        let interval = signposter.beginInterval("Extract Thumbnail", id: signposter.makeSignpostID())
        defer { signposter.endInterval("Extract Thumbnail", interval) }
        let asset = AVURLAsset(url: url)
        let audioTrackCount = try await asset.loadTracks(withMediaType: .audio).count
        guard audioTrackCount == 0 else { throw PreviewFailure.unexpectedAudio }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.maximumSize = CGSize(width: 160, height: 90)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let result = try await generator.image(at: CMTime(value: 6, timescale: 12))
        try Task.checkCancellation()
        return DemoPreview(image: result.image, actualSeconds: result.actualTime.seconds, audioTrackCount: audioTrackCount)
    }

    // macOS 14-compatible writer input; asynchronous finishing and image extraction.
    private func writeClip(to url: URL) async throws {
        let signposter = PreviewInstrumentation.signposter
        let interval = signposter.beginInterval("Encode Synthetic Clip", id: signposter.makeSignpostID())
        defer { signposter.endInterval("Encode Synthetic Clip", interval) }
        let width = 320, height = 180
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ])
        guard writer.canAdd(input) else { throw PreviewFailure.writer }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? PreviewFailure.writer }
        defer { if writer.status == .writing { writer.cancelWriting() } }
        writer.startSession(atSourceTime: .zero)

        // Fixed 12-frame, 1-second clip. Bound the readiness wait for the whole append loop.
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(3)
        for frame in 0..<12 {
            while !input.isReadyForMoreMediaData {
                try Task.checkCancellation()
                guard writer.status == .writing else { throw writer.error ?? PreviewFailure.writer }
                guard clock.now < deadline else { throw PreviewFailure.timeout }
                try await clock.sleep(for: .milliseconds(10))
            }
            try Task.checkCancellation()
            guard clock.now < deadline else { throw PreviewFailure.timeout }
            guard let pool = adaptor.pixelBufferPool else { throw PreviewFailure.buffer }
            var pixelBuffer: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixelBuffer) == kCVReturnSuccess,
                  let pixelBuffer else { throw PreviewFailure.buffer }
            try paint(pixelBuffer, frame: frame, width: width, height: height)
            guard adaptor.append(pixelBuffer, withPresentationTime: CMTime(value: Int64(frame), timescale: 12)) else {
                throw writer.error ?? PreviewFailure.writer
            }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: 12, timescale: 12))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? PreviewFailure.writer }
        try Task.checkCancellation()
    }

    private func paint(_ buffer: CVPixelBuffer, frame: Int, width: Int, height: Int) throws {
        guard CVPixelBufferLockBaseAddress(buffer, []) == kCVReturnSuccess else { throw PreviewFailure.buffer }
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let address = CVPixelBufferGetBaseAddress(buffer) else { throw PreviewFailure.buffer }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<height {
            let row = address.advanced(by: y * stride).assumingMemoryBound(to: UInt8.self)
            for x in 0..<width {
                let stripe = (x + frame * 14) / 55 % 3
                let wave = y > 85 + frame * 2
                let color: (UInt8, UInt8, UInt8) = switch (stripe, wave) {
                case (0, false): (34, 157, 184)
                case (1, false): (235, 191, 73)
                case (2, false): (91, 72, 163)
                default: (19, 46, 64)
                }
                row[x * 4] = color.2
                row[x * 4 + 1] = color.1
                row[x * 4 + 2] = color.0
                row[x * 4 + 3] = 255
            }
        }
    }
}
