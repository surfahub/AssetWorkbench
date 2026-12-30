import SwiftUI

@main
struct AssetWorkbenchApp: App {
    var body: some Scene {
        WindowGroup("Asset Workbench") {
            Workbench()
                .frame(minWidth: 850, minHeight: 520)
        }
        .defaultSize(width: 1040, height: 650)
    }
}

struct Workbench: View {
    @State private var catalog = Catalog(assets: Asset.examples, selectedID: Asset.examples.first?.id)
    @State private var preview = PreviewModel()
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(.mint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("ASSET WORKBENCH").font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(2)
                    Text("Media catalog").font(.title2.bold())
                }
                Spacer()
                Label("SYNTHETIC LIBRARY", systemImage: "circle.fill")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.mint)
            }
            .padding(24)
            .background(Color(red: 0.11, green: 0.16, blue: 0.19))
            .foregroundStyle(.white)
            HSplitView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        TextField("Filter assets", text: $catalog.query)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("Filter assets")
                        Picker("Sort", selection: $catalog.sort) {
                            ForEach(AssetSort.allCases) { Text($0.rawValue).tag($0) }
                        }.fixedSize()
                    }
                    .padding([.horizontal, .top], 16)
                    HStack {
                        Text("\(catalog.rows.count) / \(catalog.assets.count) assets").font(.caption.monospacedDigit())
                        Spacer()
                        Button("Clear selection") { catalog.selectedID = nil }
                            .disabled(catalog.selectedID == nil)
                    }.padding(.horizontal, 16)
                    AssetTable(rows: catalog.rows, selectedID: $catalog.selectedID)
                    if catalog.rows.isEmpty {
                        Text("No matches. Try another search.").foregroundStyle(.secondary).padding(.horizontal, 16)
                    }
                    Text("Native AppKit table · Arrow keys to navigate").font(.caption).foregroundStyle(.secondary)
                        .padding([.horizontal, .bottom], 16)
                }.frame(minWidth: 480)
                inspector.frame(minWidth: 300, idealWidth: 320)
            }
        }
        .background(.background)
        .onChange(of: catalog.selected?.id, initial: true) { _, id in preview.select(id) }
        .onDisappear { preview.select(nil) }
    }

    @ViewBuilder private var inspector: some View {
        if let asset = catalog.selected {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.11, green: 0.16, blue: 0.19))
                        Image(systemName: asset.kind.symbol).font(.system(size: 52, weight: .light)).foregroundStyle(.mint)
                    }
                    .frame(height: 148)
                    .accessibilityHidden(true)
                    Text("METADATA INSPECTOR").font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
                    Text(asset.name).font(.title.bold())
                    Divider()
                    LabeledContent("Media type", value: asset.kind.rawValue)
                    LabeledContent("Specification", value: asset.spec)
                    LabeledContent("Estimated size", value: "\(asset.sizeMB) MB")
                    LabeledContent("Collection", value: asset.collection)
                    Divider()
                    Text("Illustrative metadata only. No personal media is loaded or played.").font(.caption).foregroundStyle(.secondary)
                    if asset.kind == .video { previewPanel(asset) }
                    Spacer()
                }.padding(24)
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: "sidebar.right").font(.largeTitle).foregroundStyle(.secondary)
                Text("Select an asset").font(.title2.bold())
                Text(catalog.selectedID == nil ? "Choose a row to inspect its metadata." : "Your selection is hidden by the filter.").foregroundStyle(.secondary)
                Spacer()
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func previewPanel(_ asset: Asset) -> some View {
        Text("DEMO PREVIEW").font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
        Text("An abstract generated clip, unrelated to this fictional record.").font(.caption).foregroundStyle(.secondary)
        let state = preview.selectedID == asset.id ? preview.state : .idle
        switch state {
        case .running(let stage):
            ProgressView(stage.rawValue)
            Button("Cancel") { preview.cancel() }
        case .ready(let result):
            Image(result.image, scale: 1, label: Text("Abstract generated thumbnail"))
                .resizable().aspectRatio(contentMode: .fit)
                .frame(maxWidth: 260)
            Text("Thumbnail: \(result.image.width) × \(result.image.height) · Silent")
                .font(.caption.monospacedDigit())
            Button("Generate again") { preview.generate(for: asset.id) }
        case .failed(let message):
            Text(message).foregroundStyle(.secondary)
            Button("Retry demo preview") { preview.generate(for: asset.id) }
        case .cancelled:
            Text("Cancelled").foregroundStyle(.secondary)
            Button("Generate demo preview") { preview.generate(for: asset.id) }
        case .idle:
            Button("Generate demo preview") { preview.generate(for: asset.id) }
        }
    }
}
