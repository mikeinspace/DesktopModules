import SwiftUI

struct ThemeGallery: View {
    let selected:ModuleTheme?
    let choose:(ModuleTheme) -> Void
    @State private var hovered:ModuleTheme?
    private var preview:ModuleTheme { hovered ?? selected ?? .pine }
    private func background(_ palette:ModuleTheme) -> LinearGradient {
        let stops = [palette.color] + (palette.gradientStops.isEmpty ? [palette.color] : palette.gradientStops)
        return LinearGradient(colors:stops.map { Color(nsColor:$0.appKitColor) },startPoint:.topLeading,endPoint:.bottomTrailing)
    }

    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Theme gallery").font(.headline)
                Spacer()
                Text(preview.rawValue).quietText()
            }
            HStack(spacing:10) {
                VStack(alignment:.leading,spacing:9) {
                    Label("Projects",systemImage:"folder").font(.headline)
                    Label("Artwork",systemImage:"folder.fill").padding(5)
                        .overlay(RoundedRectangle(cornerRadius:5).stroke(Color(nsColor:preview.accent)))
                    Label("Brief.txt",systemImage:"doc")
                }.foregroundStyle(preview.color.prefersLightText ? Color.white : Color.black)
                Spacer()
                VStack(alignment:.leading,spacing:12) {
                    Text("Scratchpad").bold()
                    Label("Review brief",systemImage:"checkmark.circle.fill")
                    Label("Export icons",systemImage:"circle")
                }.foregroundStyle(Color(nsColor:ModuleBackground.Color(hex:preview.scratchpadColors.text).appKitColor))
                    .padding(12).background(Color(nsColor:ModuleBackground.Color(hex:preview.scratchpadColors.paper).appKitColor),
                                            in:RoundedRectangle(cornerRadius:9))
            }.padding(12).background(background(preview),in:RoundedRectangle(cornerRadius:14))
            LazyVGrid(columns:[GridItem(.fixed(172)),GridItem(.fixed(172))],spacing:6) {
                ForEach(ModuleTheme.allCases,id:\.rawValue) { palette in
                    Button { choose(palette) } label: {
                        HStack(spacing:6) {
                            Image(nsImage:palette.swatch)
                            Text(palette.rawValue).lineLimit(1)
                            Spacer(minLength:0)
                            if selected == palette { Image(systemName:"checkmark") }
                        }.padding(6).contentShape(Rectangle())
                            .background(Color.primary.opacity(hovered == palette ? 0.09 : 0),in:RoundedRectangle(cornerRadius:6))
                    }.buttonStyle(.plain).onHover { inside in
                        if inside { hovered = palette } else if hovered == palette { hovered = nil }
                    }
                }
            }
        }.padding(14).frame(width:390)
    }
}
