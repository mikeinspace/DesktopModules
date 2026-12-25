import SwiftUI
import UIKit

/// Where the controls that follow a finger are, such as dials and game boards, measured across all the pages.
@MainActor
enum DragAreas {
    static let space = "pages"
    static var frames: [UUID: CGRect] = [:]

    static func cover(_ point: CGPoint) -> Bool { frames.values.contains { $0.contains(point) } }
}

extension View {
    /// Marks a control that follows a finger. A swipe that starts there never turns the page.
    func dragArea() -> some View { modifier(DragArea()) }
}

private struct DragArea: ViewModifier {
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                let frame: CGRect = proxy.frame(in: .named(DragAreas.space))
                Color.clear
                    .onChange(of: frame, initial: true) { DragAreas.frames[id] = frame }
                    .onDisappear { DragAreas.frames[id] = nil }
            }
        }
    }
}

final class PageScrollView: UIScrollView {
    /// UIKit would leave a swipe that starts on a menu or a text field to that control.
    override func touchesShouldCancel(in view: UIView) -> Bool { true }

    override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        if gesture === panGestureRecognizer {
            guard let pages = subviews.first else { return false }
            // The pan starts a little after the touch, so look back to where the finger came down.
            let moved = panGestureRecognizer.translation(in: pages), point = panGestureRecognizer.location(in: pages)
            if DragAreas.cover(CGPoint(x: point.x - moved.x, y: point.y - moved.y)) { return false }
        }
        return super.gestureRecognizerShouldBegin(gesture)
    }
}

/// Side-by-side pages. SwiftUI's own paging can't leave a swipe on a dial to the dial.
struct Pager<Content: View>: UIViewControllerRepresentable {
    let count: Int
    @Binding var page: Int
    /// Runs when a swipe settles on another page.
    @ViewBuilder let content: Content

    func makeUIViewController(context: Context) -> PagerController<Content> {
        PagerController(content: content, count: count, page: page)
    }

    func updateUIViewController(_ pager: PagerController<Content>, context: Context) {
        pager.turned = { if page != $0 { page = $0 } }
        pager.host.rootView = content
        pager.show(page, of: count, animated: !context.environment.accessibilityReduceMotion)
    }
}

final class PagerController<Content: View>: UIViewController, UIScrollViewDelegate {
    let host: UIHostingController<Content>
    var turned: (Int) -> Void = { _ in }
    private let scroll = PageScrollView()
    private var count: Int
    private var page: Int
    private var sharpener: Timer?

    init(content: Content, count: Int, page: Int) {
        host = UIHostingController(rootView: content)
        self.count = count
        self.page = page
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        scroll.isPagingEnabled = true
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.contentInsetAdjustmentBehavior = .never
        // Games and keys answer the moment they are touched.
        scroll.delaysContentTouches = false
        scroll.delegate = self
        // A page lifted by the keyboard passes under the status bar, not over it.
        view.clipsToBounds = true
        view.addSubview(scroll)
        addChild(host)
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        // The pages come before the scroll bars, which UIKit adds later.
        scroll.insertSubview(host.view, at: 0)
        host.didMove(toParent: self)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardMoved(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = view.bounds.size
        guard size.width > 0, scroll.bounds.size != size || host.view.frame.width != size.width * CGFloat(count) else { return }
        // A lifted page keeps its lift, which `frame` would get wrong.
        scroll.bounds.size = size
        scroll.center = CGPoint(x: size.width / 2, y: size.height / 2)
        resize()
        scroll.contentOffset.x = CGFloat(page) * size.width
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Cards change without a layout pass here, so check now and then for layers drawn at the usual scale.
        sharpener = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sharpen() }
        }
        DispatchQueue.main.async { [weak self] in self?.sharpen() }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        sharpener?.invalidate()
    }

    func show(_ page: Int, of count: Int, animated: Bool) {
        let resized = self.count != count
        self.count = count
        if resized { resize() }
        guard self.page != page || resized else { return }
        self.page = page
        let target = CGPoint(x: CGFloat(page) * scroll.bounds.width, y: 0)
        if !scroll.isDragging, !scroll.isDecelerating { scroll.setContentOffset(target, animated: animated && !resized) }
        DispatchQueue.main.async { [weak self] in self?.sharpen() }
    }

    private func resize() {
        let size = CGSize(width: view.bounds.width * CGFloat(count), height: view.bounds.height)
        scroll.contentSize = size
        host.view.frame = CGRect(origin: .zero, size: size)
    }

    private func settle() {
        guard scroll.bounds.width > 0 else { return }
        page = min(count - 1, max(0, Int((scroll.contentOffset.x / scroll.bounds.width).rounded())))
        turned(page)
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settle() }
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) { if !decelerate { settle() } }
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { view.endEditing(true) }

    /// Lifts the page just far enough to show the text being typed.
    @objc private func keyboardMoved(_ note: Notification) {
        guard let window = view.window, let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        var lift: CGFloat = 0
        if end.minY < window.screen.bounds.maxY, let field = host.view.firstResponder {
            let frame = field.convert(field.bounds, to: window)
            // The frame is where the field is now, which may already be lifted.
            lift = max(0, frame.maxY - scroll.transform.ty + 44 - window.convert(end, from: window.screen.coordinateSpace).minY)
        }
        UIView.animate(withDuration: duration) { self.scroll.transform = CGAffineTransform(translationX: 0, y: -lift) }
    }

    /// SwiftUI draws text for the screen's scale and then stretches it with its card. Give each view that draws
    /// itself the pixels it covers, so magnified text stays sharp.
    private func sharpen() {
        guard let window = view.window else { return }
        let visible = scroll.bounds.insetBy(dx: -1, dy: 0)
        func visit(_ view: UIView) {
            let origin = view.convert(CGPoint.zero, to: window), unit = view.convert(CGPoint(x: 1, y: 0), to: window)
            let scale = window.screen.scale * max(1, hypot(unit.x - origin.x, unit.y - origin.y))
            if view.drawsItself, abs(view.contentScaleFactor - scale) > 0.01 {
                view.contentScaleFactor = scale
                view.setNeedsDisplay()
            }
            for subview in view.subviews { visit(subview) }
        }
        for page in host.view.subviews where page.convert(page.bounds, to: scroll).intersects(visible) { visit(page) }
    }
}

private extension UIView {
    var firstResponder: UIView? {
        if isFirstResponder { return self }
        for subview in subviews { if let found = subview.firstResponder { return found } }
        return nil
    }

    var drawsItself: Bool {
        let selector = #selector(UIView.draw(_:))
        return !(self is UIControl) && method(for: selector) != UIView.instanceMethod(for: selector)
    }
}
