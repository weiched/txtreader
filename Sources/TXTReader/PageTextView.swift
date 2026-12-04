import SwiftUI

/// NSTextView 承载当前页文本（与分页器使用完全相同的排版参数）
struct PageTextView: NSViewRepresentable {
    let text: NSAttributedString
    let width: CGFloat

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        let tv = NSTextView(frame: .zero)
        tv.isEditable = false
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = false
        tv.textContainer?.size = CGSize(width: 600, height: 100_000)
        tv.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.topAnchor.constraint(equalTo: container.topAnchor),
            tv.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            tv.widthAnchor.constraint(equalTo: container.widthAnchor),
            tv.heightAnchor.constraint(lessThanOrEqualTo: container.heightAnchor),
        ])
        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let tv = nsView.subviews.first as? NSTextView else { return }
        tv.textContainer?.widthTracksTextView = false
        tv.textContainer?.size = CGSize(width: width, height: 100_000)
        tv.textStorage?.setAttributedString(text)
    }
}

/// 透明窗口 + 背景拖拽移动
struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async {
            guard let w = v.window else { return }
            w.isOpaque = false
            w.backgroundColor = .clear
            w.isMovableByWindowBackground = true
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.acceptsMouseMovedEvents = true
            w.setFrameAutosaveName("ReaderMainWindow")
        }
        return v
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
