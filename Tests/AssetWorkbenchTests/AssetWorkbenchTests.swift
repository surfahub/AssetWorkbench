import AppKit
import Testing
@testable import AssetWorkbench

@MainActor
struct AssetWorkbenchTests {
    @Test func sortedAndFilteredIdentity() {
        let first = Asset.examples[0]
        var catalog = Catalog(assets: Asset.examples, selectedID: first.id)
        catalog.sort = .size
        #expect(catalog.rows.first?.id == first.id)
        catalog.sort = .name
        #expect(catalog.selected?.id == first.id)
        catalog.query = "room"
        #expect(catalog.rows.count == 1)
        #expect(catalog.selected == nil)
        #expect(catalog.selectedID == first.id)
        catalog.query = ""
        #expect(catalog.selected?.id == first.id)
    }

    @Test func tableReloadPreservesUUIDWithoutFeedback() throws {
        let coordinator = AssetTable.Coordinator()
        let scroll = coordinator.makeScrollView()
        let table = try #require(scroll.documentView as? NSTableView)
        let id = Asset.examples[0].id
        var events: [UUID?] = []
        coordinator.update(rows: Asset.examples, selectedID: id) { events.append($0) }
        #expect(table.selectedRow == 0)
        let reversed = Array(Asset.examples.reversed())
        coordinator.update(rows: reversed, selectedID: id) { events.append($0) }
        #expect(table.selectedRow == 4)
        coordinator.update(rows: [Asset.examples[1]], selectedID: id) { events.append($0) }
        #expect(table.selectedRow == -1)
        coordinator.update(rows: reversed, selectedID: id) { events.append($0) }
        #expect(table.selectedRow == 4)
        #expect(events.isEmpty)
        coordinator.detach()
        #expect(table.delegate == nil)
        #expect(table.dataSource == nil)
    }

    @Test func nativeSelectionMapsToIDAndDeduplicates() throws {
        let coordinator = AssetTable.Coordinator()
        let scroll = coordinator.makeScrollView()
        let table = try #require(scroll.documentView as? NSTableView)
        var previous: [UUID?] = []
        var current: [UUID?] = []
        coordinator.update(rows: Asset.examples, selectedID: nil) { previous.append($0) }
        coordinator.update(rows: Asset.examples, selectedID: nil) { current.append($0) }
        table.selectRowIndexes(IndexSet(integer: 2), byExtendingSelection: false)
        #expect(current == [Asset.examples[2].id])
        // Also deliver the delegate callback directly to verify duplicate delivery is ignored.
        let notification = Notification(name: NSTableView.selectionDidChangeNotification, object: table)
        coordinator.tableViewSelectionDidChange(notification)
        coordinator.tableViewSelectionDidChange(notification)
        #expect(previous.isEmpty)
        #expect(current == [Asset.examples[2].id])
        table.deselectAll(nil)
        #expect(current == [Asset.examples[2].id, nil])
        coordinator.tableViewSelectionDidChange(notification)
        #expect(current == [Asset.examples[2].id, nil])
    }

    @Test func nativeRowsExposeMetadata() throws {
        let coordinator = AssetTable.Coordinator()
        let scroll = coordinator.makeScrollView()
        let table = try #require(scroll.documentView as? NSTableView)
        coordinator.update(rows: Asset.examples, selectedID: nil) { _ in }
        #expect(coordinator.numberOfRows(in: table) == 5)
        let cell = try #require(coordinator.tableView(table, viewFor: table.tableColumns.first, row: 0) as? NSTextField)
        #expect(cell.stringValue == "Coastal light")
        #expect(cell.accessibilityLabel() == "Asset: Coastal light")
        #expect(coordinator.tableView(table, viewFor: table.tableColumns.first, row: -1) == nil)
    }
}
