import AppKit

enum PanelAlignment {
    static func nearest(_ edges: [CGFloat], to targets: [CGFloat]) -> (delta: CGFloat, guide: CGFloat)? {
        var best: (delta: CGFloat, guide: CGFloat)?
        for edge in edges {
            for target in targets where abs(target - edge) <= 7 {
                if abs(target - edge) < abs(best?.delta ?? 8) { best = (target - edge, target) }
            }
        }
        return best
    }
}

@MainActor final class PanelDrag {
    private let original: CGRect
    private let mouse: CGPoint
    private let neighbours: [CGRect]
    private var guides = [NSPanel]()

    init(_ window: NSWindow) {
        original = window.frame
        mouse = NSEvent.mouseLocation
        neighbours = NSApp.windows.compactMap {
            $0 is DesktopPanel && $0 !== window && $0.isVisible && !$0.isMiniaturized ? $0.frame : nil
        }
    }

    func update(_ window: NSWindow, corner: ModuleCorner? = nil) {
        let point = NSEvent.mouseLocation
        let bounds = (NSScreen.screens.first { $0.frame.contains(point) } ?? window.screen)?.visibleFrame ?? original.insetBy(dx:-500,dy:-500)
        var delta = CGPoint(x: point.x - mouse.x, y: point.y - mouse.y)
        var rect = corner?.resized(original, delta: delta, minimum: window.minSize, within: bounds)
            ?? original.offsetBy(dx:delta.x, dy:delta.y)
        if !NSEvent.modifierFlags.contains(.option) && !UserDefaults.standard.bool(forKey:"DisableSnapping") {
            let targets = [bounds] + neighbours.filter { $0.intersects(bounds) }
            let x = PanelAlignment.nearest(corner.map { [$0.left ? rect.minX : rect.maxX] } ?? [rect.minX,rect.maxX,rect.midX],
                to: targets.flatMap { [$0.minX,$0.maxX,$0.midX] })
            let y = PanelAlignment.nearest(corner.map { [$0.top ? rect.maxY : rect.minY] } ?? [rect.minY,rect.maxY,rect.midY],
                to: targets.flatMap { [$0.minY,$0.maxY,$0.midY] })
            if let corner {
                delta.x += x?.delta ?? 0
                delta.y += y?.delta ?? 0
                rect = corner.resized(original, delta:delta, minimum:window.minSize, within:bounds)
            } else {
                rect = rect.offsetBy(dx:x?.delta ?? 0, dy:y?.delta ?? 0)
            }
            guide(0, x.map { CGRect(x:$0.guide,y:bounds.minY,width:1,height:bounds.height) }, window)
            guide(1, y.map { CGRect(x:bounds.minX,y:$0.guide,width:bounds.width,height:1) }, window)
        } else { finish() }
        if rect != window.frame { window.setFrame(rect,display:true) }
    }

    private func guide(_ index:Int, _ rect:CGRect?, _ window:NSWindow) {
        guard let rect else {
            if guides.indices.contains(index) { guides[index].orderOut(nil) }
            return
        }
        while guides.count <= index {
            let guide = NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            guide.ignoresMouseEvents = true
            guide.hasShadow = false
            guide.isOpaque = false
            guide.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.8)
            guide.level = window.level
            guides.append(guide)
        }
        guides[index].setFrame(rect,display:true)
        if !guides[index].isVisible { guides[index].order(.above,relativeTo:window.windowNumber) }
    }

    func finish() { guides.forEach { $0.orderOut(nil) } }

    static func move(_ window:NSWindow?, event:NSEvent) {
        guard let window else { return }
        if UserDefaults.standard.bool(forKey:"DisableSnapping") { window.performDrag(with:event); return }
        let drag = PanelDrag(window)
        defer { drag.finish() }
        while let next = window.nextEvent(matching:[.leftMouseDragged,.leftMouseUp]) {
            if next.type == .leftMouseUp { break }
            drag.update(window)
        }
    }
}
