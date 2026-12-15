import AppKit

/// A scroll view that passes scroll events along axes that it can't scroll on to
/// the enclosing scroll view.
///
/// `NSScrollView` keeps every scroll event for itself, so without this a horizontal
/// ScrollView nested inside a vertical one swallows vertical scrolling while the
/// pointer is over it. An axis counts as scrollable when it's one of the
/// ScrollView's axes and the content overflows along it (see
/// ``scrollsHorizontally`` and ``scrollsVertically``).
///
/// A trackpad gesture is routed by its first event that moves, and keeps that
/// route until it ends (momentum included) so that a slightly diagonal swipe
/// doesn't switch scroll views halfway through. The gesture's opening events
/// (`mayBegin` and `began`, which usually don't move) are held back until the
/// route is known and then delivered to the chosen view first, because a scroll
/// view ignores a gesture that it didn't see begin. Mouse wheel events are routed
/// one at a time.
class NSAxisScrollView: NSScrollView {
    /// Whether the scroll view handles horizontal scrolling itself.
    var scrollsHorizontally = true
    /// Whether the scroll view handles vertical scrolling itself.
    var scrollsVertically = true

    /// The current gesture's route. `nil` until the gesture moves, `true` when its
    /// events go to the next responder.
    private var forwardsCurrentGesture: Bool?
    /// The current gesture's opening events, held back until it has a route.
    private var heldEvents: [NSEvent] = []

    private func shouldForward(_ event: NSEvent) -> Bool {
        if abs(event.scrollingDeltaY) >= abs(event.scrollingDeltaX) {
            !scrollsVertically
        } else {
            !scrollsHorizontally
        }
    }

    private func deliver(_ event: NSEvent, forward: Bool) {
        if forward {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        // Mouse wheel events have no phases.
        guard !event.phase.isEmpty || !event.momentumPhase.isEmpty else {
            deliver(event, forward: shouldForward(event))
            return
        }

        if event.phase.contains(.began) || event.phase.contains(.mayBegin) {
            if event.phase.contains(.mayBegin) || forwardsCurrentGesture != nil {
                heldEvents = []
            }
            forwardsCurrentGesture = nil
        }

        let forward: Bool
        if let forwardsCurrentGesture {
            forward = forwardsCurrentGesture
        } else {
            let moves = event.scrollingDeltaX != 0 || event.scrollingDeltaY != 0
            let ends = event.phase.contains(.ended) || event.phase.contains(.cancelled)
            if moves {
                forward = shouldForward(event)
            } else if !ends && event.momentumPhase.isEmpty {
                heldEvents.append(event)
                return
            } else {
                forward = false
            }
            forwardsCurrentGesture = forward

            let openingEvents = heldEvents
            heldEvents = []
            for openingEvent in openingEvents {
                deliver(openingEvent, forward: forward)
            }
        }

        deliver(event, forward: forward)

        if event.momentumPhase.contains(.ended)
            || event.momentumPhase.contains(.cancelled)
            || event.phase.contains(.cancelled)
        {
            forwardsCurrentGesture = nil
        }
    }
}
