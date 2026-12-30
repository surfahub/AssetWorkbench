import AppKit
import SwiftUI

@MainActor
struct AssetTable: NSViewRepresentable {
    let rows: [Asset]
    @Binding var selectedID: UUID?

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        context.coordinator.makeScrollView()
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let selection = $selectedID
        context.coordinator.update(rows: rows, selectedID: selectedID) {
            if selection.wrappedValue != $0 { selection.wrappedValue = $0 }
        }
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        coordinator.detach()
    }

    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        private(set) var rows: [Asset] = []
        private(set) weak var table: NSTableView?
        private var intendedSelection: UUID?
        private var isApplying = false
        private var onSelection: ((UUID?) -> Void)?

        func makeScrollView() -> NSScrollView {
            let table = NSTableView()
            table.setAccessibilityLabel("Media asset catalog")
            table.usesAlternatingRowBackgroundColors = true
            table.selectionHighlightStyle = .regular
            table.allowsMultipleSelection = false
            table.allowsEmptySelection = true
            table.rowHeight = 44
            table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
            for (id, title, width) in [("name", "Asset", 235.0), ("kind", "Type", 100.0), ("size", "Size", 85.0)] {
                let column = NSTableColumn(identifier: .init(id))
                column.title = title
                column.width = width
                column.minWidth = 70
                table.addTableColumn(column)
            }
            table.dataSource = self
            table.delegate = self
            self.table = table
            let scroll = NSScrollView()
            scroll.documentView = table
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            scroll.borderType = .noBorder
            return scroll
        }

        func update(rows: [Asset], selectedID: UUID?, onSelection: @escaping (UUID?) -> Void) {
            self.onSelection = onSelection
            intendedSelection = selectedID
            isApplying = true
            defer { isApplying = false }
            if self.rows != rows {
                self.rows = rows
                table?.reloadData()
            }
            guard let table else { return }
            let target = selectedID.flatMap { id in rows.firstIndex { $0.id == id } }
            if let target {
                if table.selectedRow != target { table.selectRowIndexes(IndexSet(integer: target), byExtendingSelection: false) }
            } else if table.selectedRow != -1 {
                table.deselectAll(nil)
            }
        }

        func detach() {
            table?.delegate = nil
            table?.dataSource = nil
            onSelection = nil
            table = nil
        }

        func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard rows.indices.contains(row), let column = tableColumn else { return nil }
            let asset = rows[row]
            let text: String
            switch column.identifier.rawValue {
            case "name": text = asset.name
            case "kind": text = asset.kind.rawValue
            case "size": text = "\(asset.sizeMB) MB"
            default: return nil
            }
            let cell = NSTextField(labelWithString: text)
            cell.font = column.identifier.rawValue == "name" ? .systemFont(ofSize: 13, weight: .semibold) : .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            cell.lineBreakMode = .byTruncatingTail
            cell.setAccessibilityLabel("\(column.title): \(text)")
            return cell
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard !isApplying, let table, notification.object as? NSTableView === table else { return }
            let index = table.selectedRow
            let selected = rows.indices.contains(index) ? rows[index].id : nil
            guard selected != intendedSelection else { return }
            // A deselection notification after a reload/filter cannot clear a hidden UUID.
            if selected == nil, let intendedSelection, !rows.contains(where: { $0.id == intendedSelection }) { return }
            intendedSelection = selected
            onSelection?(selected)
        }
    }
}
