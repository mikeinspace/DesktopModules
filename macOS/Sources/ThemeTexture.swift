import AppKit

/// A premium material is a fixed-size, two-pixels-per-point veneer. Resizing
/// exposes another part of the same surface rather than resampling the grain.
/// Tile coordinates use a top-left origin, so the grain remains anchored to
/// the top-left of a panel during a resize.
enum PremiumTextureGrid {
    struct Tile: Equatable {
        let rect: CGRect
        let mirrorX: Bool
        let mirrorY: Bool
    }

    static func tiles(in size: CGSize, imageSize: CGSize) -> [Tile] {
        let tile = CGSize(width: imageSize.width / 2, height: imageSize.height / 2)
        guard size.width.isFinite, size.height.isFinite,
              tile.width.isFinite, tile.height.isFinite,
              size.width > 0, size.height > 0, tile.width > 0, tile.height > 0 else { return [] }
        let columns = Int(ceil(size.width / tile.width))
        let rows = Int(ceil(size.height / tile.height))
        return (0..<rows).flatMap { row in
            (0..<columns).map { column in
                // Reflect each adjacent copy to keep the shared edges continuous.
                Tile(rect: CGRect(x: CGFloat(column) * tile.width,
                                  y: CGFloat(row) * tile.height,
                                  width: tile.width, height: tile.height),
                     mirrorX: !column.isMultiple(of: 2), mirrorY: !row.isMultiple(of: 2))
            }
        }
    }
}

extension ModuleTheme {
    /// Themes drawn from a bundled picture of a material, and the picture's name.
    static let materials: [(theme: ModuleTheme, resource: String)] = [
        (.walnut, "Walnut"), (.verdeAlpi, "VerdeAlpi"), (.leather, "Leather"),
        (.goldLeaf, "GoldLeaf"), (.crushedVelvet, "CrushedVelvet"), (.damascusSteel, "DamascusSteel")
    ]

    var usesSlabTexture: Bool { Self.materials.contains { $0.theme == self } || craft != nil }

    /// Materials with a strong pattern, where the Island's pages without cards get a sheet to sit on.
    var hasBusyMaterial: Bool { self == .goldLeaf || self == .crushedVelvet || self == .damascusSteel }

    /// How much white lies over a light material behind a card.
    var cardVeil: Double { self == .goldLeaf ? 0.65 : 0.55 }

    /// How far a dark material is quieted behind a card so small text stays readable.
    var cardShade: Double {
        switch self {
        case .crushedVelvet: 0.42
        case .damascusSteel: 0.55
        default: 0.30
        }
    }

    var headerTexture: NSImage? { Self.textures[self] }

    /// Panel headers hold a title and controls, so some themes draw a separate strip there.
    var panelTexture: NSImage? { Self.strips[self] ?? headerTexture }
    var drawsTitleStrip: Bool { Self.strips[self] != nil }
    private static let strips: [ModuleTheme: NSImage] = CraftTexture.image(.aqua, strip: true).map { [.aqua: $0] } ?? [:]

    private static let textures: [ModuleTheme: NSImage] = {
        var textures: [ModuleTheme: NSImage] = [:]
        for (theme, resource) in materials {
            if let url = Bundle.main.url(forResource: resource, withExtension: "png") {
                textures[theme] = NSImage(contentsOf: url)
            }
        }
        for craft in [ThemeCraft.departures, .aqua] {
            textures[craft.theme] = CraftTexture.image(craft)
        }
        return textures
    }()
}
