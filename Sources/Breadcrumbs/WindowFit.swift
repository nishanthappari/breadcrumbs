import AppKit
import SwiftUI

extension View {
    /// Keeps the MenuBarExtra window exactly as tall as this view, top edge pinned under the menu
    /// bar. On macOS 27 the window no longer follows its content when it grows (main → Settings),
    /// so the taller page was centred in the old frame and lost its header and footer.
    func fitsWindowHeight() -> some View { modifier(WindowHeightFit()) }
}

private struct WindowHeightFit: ViewModifier {
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            // Always the ideal height, even while the window is still the wrong size.
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .background(WindowHeightSetter(height: height).frame(width: 0, height: 0))
    }
}

private struct WindowHeightSetter: NSViewRepresentable {
    let height: CGFloat

    func makeNSView(context: Context) -> SetterView { SetterView() }
    func updateNSView(_ nsView: SetterView, context: Context) { nsView.height = height }

    final class SetterView: NSView {
        var height: CGFloat = 0 { didSet { if height != oldValue { scheduleFit() } } }
        private var observer: NSObjectProtocol?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observer.map(NotificationCenter.default.removeObserver)
            observer = nil
            guard let window else { return }
            // Reopening may restore a stale frame.
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
            ) { [weak self] _ in MainActor.assumeIsolated { self?.scheduleFit() } }
            scheduleFit()
        }

        /// Not during the SwiftUI update that changed the height.
        private func scheduleFit() {
            DispatchQueue.main.async { [weak self] in self?.fit() }
        }

        private func fit() {
            guard let window, height > 0 else { return }
            var frame = window.frame
            let target = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: frame.width, height: height)).height
            guard abs(frame.height - target) > 0.5 else { return }
            frame.origin.y = frame.maxY - target
            frame.size.height = target
            window.setFrame(frame, display: true)
        }

        deinit { observer.map(NotificationCenter.default.removeObserver) }
    }
}
