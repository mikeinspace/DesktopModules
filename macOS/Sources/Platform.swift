import SwiftUI

/// The few places where a card differs between the Mac and the iPhone.
enum Platform {
    #if os(macOS)
    static let touch = false
    static let device = "Mac"
    static let press = "Click"
    #else
    static let touch = true
    static let device = "iPhone"
    static let press = "Tap"
    #endif
}

#if os(macOS)
extension View {
    /// Marks a control that follows a drag, so the iPhone doesn't turn the page there. The Mac has no pages to turn.
    func dragArea() -> some View { self }

    /// A pop-up menu for a picker. The iPhone's own label ignores the card's type size, so it draws one with this title.
    func cardMenu(_ title: String) -> some View { self }
}
#endif
