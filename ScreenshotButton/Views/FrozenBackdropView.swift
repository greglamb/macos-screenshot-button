import AppKit

/// Shows a still picture of a display under its `OverlayView`, with a label
/// that says why nothing on this display moves. The picture is layer contents,
/// so a pointer move redraws only the highlight above it.
final class FrozenBackdropView: NSView {
    private let image: CGImage

    init(image: CGImage, overlay: OverlayView) {
        self.image = image
        super.init(frame: CGRect(origin: .zero, size: overlay.frame.size))
        wantsLayer = true
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        addSubview(overlay)
        addLabel()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.contentsGravity = .resize
        layer?.contents = image
    }

    private func addLabel() {
        let text = NSTextField(labelWithString: "Frozen — press Esc to cancel")
        text.font = .systemFont(ofSize: 13, weight: .medium)
        text.textColor = .white
        text.translatesAutoresizingMaskIntoConstraints = false

        let pill = ClickThroughView()
        pill.wantsLayer = true
        pill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.7).cgColor
        pill.layer?.cornerRadius = 14
        pill.translatesAutoresizingMaskIntoConstraints = false
        pill.addSubview(text)
        addSubview(pill)

        // At the bottom, because menus open from the top of the screen.
        NSLayoutConstraint.activate([
            text.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 14),
            text.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -14),
            text.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
            pill.heightAnchor.constraint(equalToConstant: 28),
            pill.centerXAnchor.constraint(equalTo: centerXAnchor),
            pill.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -24),
        ])
    }
}

/// Lets a click or drag on the label reach the overlay under it.
private final class ClickThroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
