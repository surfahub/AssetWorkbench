# Preview performance lab

## Instrumentation

The app uses Apple's `OSSignposter` under subsystem
`com.surfahub.AssetWorkbench`, category `Preview`.

| Static interval | Measured scope |
|---|---|
| Preview Pipeline | Accepted generator request, temporary directory setup, progress, encode, extract, and directory cleanup. |
| Encode Synthetic Clip | AVAssetWriter setup, fixed frame generation/append, asynchronous finish, and writer cleanup. |
| Extract Thumbnail | Audio-track validation and asynchronous image extraction. |
| Publish Preview State | Main-actor terminal state assignment only, after request/selection ownership succeeds; not SwiftUI layout, rendering, or a frame timeline. |

The same signposter generates a fresh opaque signpost ID for each interval,
including concurrent independent windows. Every begun interval is ended in
a matching `defer` (error/throw/cancellation paths included); rejected/stale
publishes do not enter the publish interval. Names are static, without
messages, filenames, draft content, model UUIDs or operation UUIDs.

A future manual Instruments recording can filter these signposts by subsystem
and category while triggering the demo preview; see Apple's
[Recording Performance Data](https://developer.apple.com/documentation/os/recording-performance-data).
Instrumentation and exercising code paths are not equivalent to capturing or
inspecting a trace. No trace was captured in this lab.

## Reproduce the clock benchmark

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
ASSET_WORKBENCH_BENCHMARK=1 nice -n 12 swift test --jobs 2 --filter PreviewBenchmarkTests
```

- Debug build; same real `SyntheticPreviewGenerator` instance.
- One warmup and five sequential measured samples, excluding the warmup from
  summary. No competing test cases in the filtered run.
- Fixed synthetic clip: 320 × 180, H.264, 12 frames at 12 fps, no audio track;
  thumbnail at 0.5 s with 160 × 90 output.
- `ContinuousClock` monotonic elapsed duration around each generator call
  includes actor scheduling, temporary directory creation, AVFoundation
  encoding/decoding, and cleanup. No visual UI or main-actor publication
  in the timed interval. The progress callback is empty. Test assertions and
  printing occur after each timed call.
- Verify dimensions, zero audio tracks and owned temporary-directory cleanup
  for every iteration; no duration assertion except nonnegative elapsed time.

## Observed results

December 30, 2026 — Apple M4 Pro, 24 GiB RAM, macOS 27.3 arm64,
Apple Swift 6.4 (swiftlang-6.4.0.34.1), Xcode toolchain. Low-priority process;
no recorded thermal warning at the pre-run check. Other system activity,
encoder/cache state and OS logging configuration were not controlled.

| Iteration | Elapsed (ms) |
|---|---:|
| Warmup (excluded) | 205.370 |
| 1 | 72.586 |
| 2 | 62.295 |
| 3 | 65.954 |
| 4 | 63.915 |
| 5 | 62.697 |
| **Median (n=5)** | **63.915** |
| Min | 62.295 |
| Max | 72.586 |

This is one small local end-to-end latency observation, not evidence of an
optimization, a production workload, cross-device performance, a percentile
SLA, or a stable estimate of cold-start latency. It does not isolate stage
durations or signpost overhead; the longer warmup illustrates why the five
post-warmup measurements are reported separately. Repeat under controlled
conditions for comparisons. No personal media, audio playback, network,
foreground window, or Instruments trace was used.
