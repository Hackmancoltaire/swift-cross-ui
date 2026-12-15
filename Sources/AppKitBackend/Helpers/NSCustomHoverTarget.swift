import AppKit

final class NSCustomHoverTarget: NSView {
    var hoverChangesHandler: ((Bool) -> Void)? {
        didSet {
            if hoverChangesHandler != nil && trackingArea == nil {
                setNewTrackingArea()
            } else if hoverChangesHandler == nil, let trackingArea {
                removeTrackingArea(trackingArea)
                self.trackingArea = nil
            }
        }
    }

    private var trackingArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            self.removeTrackingArea(trackingArea)
        }
        setNewTrackingArea()
    }

    /// Whether the pointer is currently considered to be over the target.
    private var isHovered = false
    /// Observers of the enclosing clip views' bounds changes (i.e. scrolling).
    private var scrollObservers: [NSObjectProtocol] = []

    override func mouseEntered(with event: NSEvent) {
        setHovered(true)
    }

    override func mouseExited(with event: NSEvent) {
        setHovered(false)
    }

    private func setHovered(_ hovered: Bool) {
        guard hovered != isHovered else {
            return
        }
        isHovered = hovered
        hoverChangesHandler?(hovered)
    }

    // Tracking areas only fire when the mouse moves, so when an enclosing scroll
    // view scrolls the target out from under a stationary pointer (or under it),
    // the hover state would go stale. To avoid that we observe every enclosing
    // clip view and recheck the pointer's location whenever one of them scrolls.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeScrollObservers()
        guard window != nil else {
            setHovered(false)
            return
        }

        var ancestor = superview
        while let view = ancestor {
            if let clipView = view as? NSClipView {
                clipView.postsBoundsChangedNotifications = true
                let observer = NotificationCenter.default.addObserver(
                    forName: NSView.boundsDidChangeNotification,
                    object: clipView,
                    queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.recheckPointer()
                    }
                }
                scrollObservers.append(observer)
            }
            ancestor = view.superview
        }
    }

    private func recheckPointer() {
        guard hoverChangesHandler != nil, let window else {
            return
        }
        let location = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        // Only the visible part of the target counts, so that a target which has
        // been scrolled out of sight isn't considered hovered.
        setHovered(window.isKeyWindow && visibleRect.contains(location))
    }

    private func removeScrollObservers() {
        for observer in scrollObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        scrollObservers = []
    }

    deinit {
        for observer in scrollObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func setNewTrackingArea() {
        let options: NSTrackingArea.Options = [
            .mouseEnteredAndExited,
            .activeInKeyWindow,
        ]
        let area = NSTrackingArea(
            rect: self.bounds,
            options: options,
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }
}
