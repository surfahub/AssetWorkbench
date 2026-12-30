import Foundation

struct Asset: Identifiable, Equatable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        case video = "Video", audio = "Audio", image = "Image"
        var symbol: String {
            switch self {
            case .video: "film"
            case .audio: "waveform"
            case .image: "photo"
            }
        }
    }

    let id: UUID
    let name: String
    let kind: Kind
    let spec: String
    let sizeMB: Int
    let collection: String

    static let examples: [Asset] = [
        .init(id: UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1)), name: "Coastal light", kind: .video, spec: "4K · 24 fps · 00:38", sizeMB: 184, collection: "Field notes"),
        .init(id: UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2)), name: "Concrete studies", kind: .image, spec: "6048 × 4024", sizeMB: 26, collection: "Editorial"),
        .init(id: UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,3)), name: "Room tone", kind: .audio, spec: "48 kHz · Stereo · 01:12", sizeMB: 19, collection: "Sound library"),
        .init(id: UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,4)), name: "Late afternoon", kind: .video, spec: "1080p · 30 fps · 00:54", sizeMB: 92, collection: "Field notes"),
        .init(id: UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5)), name: "Paper texture", kind: .image, spec: "4096 × 4096", sizeMB: 34, collection: "Editorial")
    ]
}

enum AssetSort: String, CaseIterable, Identifiable {
    case name = "Name", kind = "Kind", size = "Largest first"
    var id: Self { self }

    func sorted(_ assets: [Asset]) -> [Asset] {
        assets.sorted { a, b in
            switch self {
            case .kind where a.kind != b.kind: return a.kind.rawValue < b.kind.rawValue
            case .size where a.sizeMB != b.sizeMB: return a.sizeMB > b.sizeMB
            default:
                if a.name != b.name { return a.name < b.name }
                return a.id.uuidString < b.id.uuidString
            }
        }
    }
}

struct Catalog: Equatable {
    let assets: [Asset]
    var sort: AssetSort = .name
    var query = ""
    // Keep logical selection while filtering; only the visible row is deselected.
    var selectedID: UUID?

    var rows: [Asset] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return sort.sorted(assets.filter {
            needle.isEmpty || $0.name.localizedCaseInsensitiveContains(needle)
                || $0.kind.rawValue.localizedCaseInsensitiveContains(needle)
                || $0.collection.localizedCaseInsensitiveContains(needle)
        })
    }

    var selected: Asset? { rows.first { $0.id == selectedID } }
}
