# Asset Workbench

A small native macOS interoperability lab: browse a fictional media catalog in an AppKit `NSTableView`, then inspect the selection in SwiftUI. Built as a Swift 6.2 package, without third-party dependencies.

**What it demonstrates**

- SwiftUI owns the query, sort order and logical selection; a real native AppKit table owns row presentation and user input.
- `NSViewRepresentable` bridges the two UI frameworks, with a main-actor coordinator acting as table data source and delegate.
- Selection follows the asset UUID rather than a transient row index. Sorting and filtering never silently select a different item; a filtered-out selection returns when the filter is cleared.
- Changing rows reloads the table only when necessary; programmatic selection is guarded against delegate feedback, and the binding callback is refreshed on every update.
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

Try selecting an asset, changing the sort menu, filtering it out, and clearing the filter. The inspector should show the original asset again. Select another row with the keyboard, then use Clear selection.

## Architecture

`Asset.swift` contains immutable synthetic metadata, deterministic sorting and selection derivation. `AssetTable.swift` holds the AppKit bridge. `AssetWorkbenchApp.swift` provides the SwiftUI workbench and inspector.

The catalog has five fixed illustrative rows, not imported media. No file chooser, media player, network, persistent user preferences, or background processing is implemented. A future separate media pipeline could connect validated local media metadata, but this lab intentionally stops at the UI interop boundary.

## Verification

On macOS 27.3 arm64, Apple Swift 6.4, SwiftPM built the executable and ran **4 Swift Testing tests successfully**. These include real instantiated `NSTableView` selection/delegate events (no window opened), not just a simulated mapping function. See [Verification.md](Verification.md) for exact coverage and limitations.

Vladislav Tugolukov — AI-assisted portfolio lab, with local build and test verification. Not a shipped or signed app.
