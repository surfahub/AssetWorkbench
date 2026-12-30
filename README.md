# Asset Workbench

A small native macOS interoperability lab: browse a fictional media catalog in an AppKit `NSTableView`, then inspect the selection in SwiftUI and generate a synthetic video thumbnail with AVFoundation. Built as a Swift 6.2 package, without third-party dependencies.

**What it demonstrates**

- SwiftUI owns the query, sort order and logical selection; a real native AppKit table owns row presentation and user input.
- `NSViewRepresentable` bridges the two UI frameworks, with a main-actor coordinator acting as table data source and delegate.
- Selection follows the asset UUID rather than a transient row index. Sorting and filtering never silently select a different item; a filtered-out selection returns when the filter is cleared.
- Changing rows reloads the table only when necessary; programmatic selection is guarded against delegate feedback, and the binding callback is refreshed on every update.
- An explicit Generate demo preview action encodes a tiny abstract silent clip and extracts a real thumbnail, with phase progress, cancellation, retry, and stale-result protection.
- Static OSSignposter intervals for the real preview pipeline, encoding, thumbnail extraction and accepted main-actor state publication.
- Native table keyboard navigation, an explicit clear-selection control and labeled cells are designed for accessibility. Interactive VoiceOver validation is pending.

## Run locally

Requirements: macOS 14+ and Swift 6.2+ (verified with Xcode 27 / Swift 6.4 on macOS 27.3 arm64). No keys, external services or file permissions needed.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift build --jobs 2
swift run AssetWorkbench
swift test --jobs 2
```

Alternatively open `Package.swift` in Xcode and run the AssetWorkbench executable scheme on My Mac.

Try selecting an asset, changing the sort menu, filtering it out, and clearing the filter. The inspector should show the original asset again. Select another row with the keyboard, then use Clear selection. Select either video row and click Generate demo preview. Switch selection or cancel during generation: the old preview must not appear in the new inspector. The generated abstract image is not media associated with the fictional row.

## Architecture

`Asset.swift` contains immutable synthetic metadata, deterministic sorting and selection derivation. `AssetTable.swift` holds the AppKit bridge. `AssetWorkbenchApp.swift` provides the SwiftUI workbench and inspector.

`DemoPreview.swift` is a single-flight actor that creates its own unique temporary directory and writes a 320 × 180 H.264 movie (12 frames at 12 fps, no audio input). It bounds the frame enqueue wait to three seconds, then uses asynchronous AVFoundation finish and image extraction, constraining the image to 160 × 90. Directory cleanup runs on success/error/cancellation (best effort; process crashes are not handled). No API accepts media file URLs. The older pixel-buffer input API preserves macOS 14 compatibility.

`PreviewModel.swift` owns the cancellable task and main-actor UI state. Each operation has a fresh UUID and the selected asset UUID; progress, success and failure may only update their matching owner. The real generator admits one request at a time; rapid retry while a previous cancelled encoder is still finishing may report busy. Cancellation invalidates visible state immediately, checks cooperatively around media work, and does not promise preemptive framework cancellation or a hard timeout on asynchronous framework calls.

The catalog has five fixed illustrative rows, not imported media. Generated frames are unrelated to the fictional metadata. No file chooser, media player, network, persistent preferences, or media access permissions are implemented.

## Performance measurement

The optional synthetic benchmark runs the same real AVFoundation pipeline as
the UI, without opening a window. Use a separate filtered test invocation:

```sh
ASSET_WORKBENCH_BENCHMARK=1 swift test --jobs 2 --filter PreviewBenchmarkTests
```

One warmup and five timed fixed-workload samples, measured with ContinuousClock.
The measured median was **63.915 ms** on Apple M4 Pro / macOS 27.3 in Debug
(one local run; no before/after optimization claim). Raw results, methodology
and measurement limitations are in [Performance.md](Performance.md).

The static signposts are suitable for a future Instruments signpost timeline.
No Instruments trace was recorded for this change.

## Verification

On macOS 27.3 arm64, Apple Swift 6.4, SwiftPM built the executable and ran **8 correctness tests successfully** (plus the opt-in benchmark, skipped by default and executed separately). These include real offline AVFoundation encoding and thumbnail extraction, cancellation cleanup, controlled stale-completion tests, and real instantiated `NSTableView` selection/delegate events (no window opened), not just a simulated mapping function. See [Verification.md](Verification.md) for exact coverage and limitations.

Vladislav Tugolukov — AI-assisted portfolio lab, with local build and test verification. Not a shipped or signed app.
