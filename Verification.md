# Verification

Run on December 30, 2026, macOS 27.3 arm64; Apple Swift 6.4 (swiftlang-6.4.0.34.1), Xcode toolchain. SwiftPM's package declares macOS 14+ / Swift 6.2; older toolchains/OS releases were not tested.

Command: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer nice -n 12 swift test --jobs 2`.

Final build succeeded and Swift Testing reported **8 tests in 2 suites passed**. (The XCTest compatibility summary lists 0 tests; the suite is Swift Testing.)

| Test | Evidence |
|---|---|
| sortedAndFilteredIdentity | Sorting, filtering and restoration preserve the logical UUID. |
| tableReloadPreservesUUIDWithoutFeedback | Actual native table restores row by UUID across reordered/filtered data; no selection callbacks from updates; detach removes delegate/data source. |
| nativeSelectionMapsToIDAndDeduplicates | Native table selection and deselection deliver delegate events automatically; duplicate delegate delivery does not emit twice; latest callback receives events. |
| nativeRowsExposeMetadata | Actual AppKit cell text and accessibility label; invalid row rejected. |
| realSilentClipAndThumbnailAreGeneratedAndCleaned | Actual generated H.264 file decoded by AVFoundation, 160 × 90 image at 0.5 s, zero audio tracks, both progress stages, empty owned temporary root after success. |
| realCancellationRemovesOwnedTemporaryDirectory | Cancellation while paused before writing, in actual generator; owned directory removed. |
| selectionABARejectsLateSuccessProgressAndFailure | Controlled non-cooperative completions, same asset A on final request, late progress/success/error cannot overwrite new result. |
| cancelAndDeselectRejectLateCompletion | Cancel and deselect invalidate ownership despite fake's late success/error. |

The macOS executable compiled. Tests instantiate native views on the main actor without a window. No foreground launch, screenshot capture, manual keyboard/VoiceOver exercise, archive, code signing, or distribution validation was performed. The UI appearance and full SwiftUI-to-AppKit interaction remain manual checks. All metadata and video frames are synthetic. No media was read from user files; no audio was played. In-flight framework cancellation after frames are written and cleanup on process termination have not been verified; the tested cancellation is before encoding. The three-second timeout bounds frame readiness, not AVFoundation finish/extraction.


## Preview performance instrumentation — December 30, 2026

Verified all 11 published baseline source/documentation blobs before edits
against commit 12e70db4dfdb2d50c239d1e890c6a44123c9faab.

- `swift build --jobs 2` succeeded with the instrumented real pipeline.
- Default `swift test --jobs 2` ran all eight existing correctness tests
  successfully, with the new optional benchmark explicitly skipped (Swift
  Testing's final summary counts nine test declarations). Actual media
  extraction, cancellation cleanup and native AppKit tests still passed.
- Isolated `ASSET_WORKBENCH_BENCHMARK=1 swift test --skip-build --filter PreviewBenchmarkTests`
  ran one test successfully, one warmup and five measured iterations. Each
  iteration checked output dimensions, zero audio tracks and temporary cleanup.
- [Performance.md](Performance.md) reports actual raw measurements and describes
  the instrumentation. No latency threshold, trace capture, signpost pairing
  verification in Instruments, comparative optimization, or GUI launch claimed.

Local ignored evidence: `.build-benchmark-build.log`,
`.build-benchmark-tests.log`, `.build-benchmark-run.log`.
