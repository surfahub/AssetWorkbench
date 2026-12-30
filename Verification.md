# Verification

Run on December 30, 2026, macOS 27.3 arm64; Apple Swift 6.4 (swiftlang-6.4.0.34.1), Xcode toolchain. SwiftPM's package declares macOS 14+ / Swift 6.2; older toolchains/OS releases were not tested.

Command: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer nice -n 12 swift test --jobs 2`.

Final build succeeded and Swift Testing reported **4 tests in 1 suite passed**. (The XCTest compatibility summary lists 0 tests; the suite is Swift Testing.)

| Test | Evidence |
|---|---|
| sortedAndFilteredIdentity | Sorting, filtering and restoration preserve the logical UUID. |
| tableReloadPreservesUUIDWithoutFeedback | Actual native table restores row by UUID across reordered/filtered data; no selection callbacks from updates; detach removes delegate/data source. |
| nativeSelectionMapsToIDAndDeduplicates | Native table selection and deselection deliver delegate events automatically; duplicate delegate delivery does not emit twice; latest callback receives events. |
| nativeRowsExposeMetadata | Actual AppKit cell text and accessibility label; invalid row rejected. |

The macOS executable compiled. Tests instantiate native views on the main actor without a window. No foreground launch, screenshot capture, manual keyboard/VoiceOver exercise, archive, code signing, or distribution validation was performed. The UI appearance and full SwiftUI-to-AppKit interaction remain manual checks. All metadata is synthetic.
