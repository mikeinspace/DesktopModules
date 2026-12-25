#if os(macOS)
import AppKit
#endif
import ImageIO
import SwiftUI

/// The background images that come with the app. A layout stores a sample's name, not a copy of its image.
enum BackgroundSample: String, CaseIterable {
    case ridgeline = "Ridgeline"
    case dunes = "Dunes"
    case paperCut = "Paper Cut"
    case marbled = "Marbled"
    case contours = "Contours"
    case silk = "Silk"
    case nightSky = "Night Sky"
    case rainyWindow = "Rainy Window"

    /// Images are drawn at half strength over this color, which also decides between light and dark text.
    var color: ModuleBackground.Color {
        switch self {
        case .ridgeline: return .init(hex: 0xc3d3e2)
        case .dunes: return .init(hex: 0xf0cfa5)
        case .paperCut: return .init(hex: 0x9fcabb)
        case .marbled: return .init(hex: 0xf1e3c6)
        case .contours: return .init(hex: 0x1d4a3f)
        case .silk: return .init(hex: 0x4a1c5c)
        case .nightSky: return .init(hex: 0x14244a)
        case .rainyWindow: return .init(hex: 0x1a3044)
        }
    }

    private static let images = NSCache<NSString, CGImage>()

    var image: CGImage? { cached("full", maxPixels: nil) }
    var thumbnail: CGImage? { cached("thumbnail", maxPixels: Self.thumbnailPixels) }

    private static let thumbnailPixels = 240

    static func thumbnail(of data: Data) -> CGImage? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap { thumbnail(from: $0, maxPixels: thumbnailPixels) }
    }

    private static func thumbnail(from source: CGImageSource, maxPixels: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ] as CFDictionary)
    }

    private func cached(_ kind: String, maxPixels: Int?) -> CGImage? {
        let key = "\(rawValue) \(kind)" as NSString
        if let image = Self.images.object(forKey: key) { return image }
        let name = rawValue.replacingOccurrences(of: " ", with: "")
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "Backgrounds"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let image: CGImage?
        if let maxPixels { image = Self.thumbnail(from: source, maxPixels: maxPixels) }
        else { image = CGImageSourceCreateImageAtIndex(source, 0, nil) }
        if let image { Self.images.setObject(image, forKey: key) }
        return image
    }
}

/// The samples, followed by the owner's own image when there is one.
struct BackgroundSampleGrid: View {
    static let outset: CGFloat = 4
    private static let tileHeight: CGFloat = 63
    private static let spacing: CGFloat = 8
    private static let columns = 4

    static func height(ownImage: Bool) -> CGFloat {
        let tiles = BackgroundSample.allCases.count + (ownImage ? 1 : 0)
        let rows = CGFloat((tiles + columns - 1) / columns)
        return rows * tileHeight + (rows - 1) * spacing + 2 * outset
    }

    var selected: BackgroundSample?
    var ownImage: CGImage?
    /// Called with nil for the owner's own image.
    var choose: (BackgroundSample?) -> Void

    var body: some View {
        let column = GridItem(.flexible(), spacing: Self.spacing)
        LazyVGrid(columns: Array(repeating: column, count: Self.columns), spacing: Self.spacing) {
            ForEach(BackgroundSample.allCases, id: \.self) { sample in
                tile(sample.rawValue, image: sample.thumbnail, isSelected: selected == sample) { choose(sample) }
            }
            if let ownImage {
                tile("Your Image", image: ownImage, isSelected: selected == nil) { choose(nil) }
            }
        }
        .padding(Self.outset)
    }

    private func tile(_ name: String, image: CGImage?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                picture(image)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.18)))
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 9).strokeBorder(Color.accentColor, lineWidth: 2).padding(-3.5)
                        }
                    }
                Text(name).font(.system(size: 11)).lineLimit(1).frame(height: 14)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func picture(_ image: CGImage?) -> some View {
        Color.secondary.opacity(0.2)
            .frame(height: 46)
            .overlay {
                if let image { Image(decorative: image, scale: 2).resizable().scaledToFill() }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
