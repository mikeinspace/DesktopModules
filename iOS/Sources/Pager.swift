import SwiftUI
import UIKit

extension View {
    /// Marks a control that follows a finger, such as a dial or a game board. A swipe that starts there never turns the page.
    func dragArea() -> some View { background { DragAreaMarker().accessibilityHidden(true) } }
}

private struct DragAreaMarker: UIViewRepresentable {
    func makeUIView(context: Context) -> DragAreaView { DragAreaView() }
    func updateUIView(_ view: DragAreaView, context: Context) {}
}

final class DragAreaView: UIView {
    private static let all = NSHashTable<DragAreaView>.weakObjects()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        Self.all.add(self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    static func covers(_ point: CGPoint, in view: UIView) -> Bool {
        all.allObjects.contains { area in
            area.window != nil && area.window === view.window && area.convert(area.bounds, to: view).contains(point)
        }
    }
}

final class PageScrollView: UIScrollView {
    override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        if gesture === panGestureRecognizer {
            let moved = panGestureRecognizer.translation(in: self)
            let point = panGestureRecognizer.location(in: self)
            if DragAreaView.covers(CGPoint(x: point.x - moved.x, y: point.y - moved.y), in: self) { return false }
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
        view.addSubview(scroll)
        addChild(host)
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        scroll.addSubview(host.view)
        host.didMove(toParent: self)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardMoved(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        scroll.transform = .identity
        let size = view.bounds.size
        guard size.width > 0, scroll.frame.size != size || host.view.frame.width != size.width * CGFloat(count) else { return }
        scroll.frame = view.bounds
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
