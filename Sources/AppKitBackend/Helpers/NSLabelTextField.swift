import AppKit

/// A text field used to display non-editable text, without an intrinsic
/// content size.
///
/// SwiftCrossUI measures text itself and gives text views explicit size
/// constraints, so a label's intrinsic content size is never used. However,
/// Auto Layout recomputes the intrinsic content size of a label whenever its
/// content changes, which was a significant cost when updating many labels
/// at once (e.g. when scrolling through a long list).
final class NSLabelTextField: NSTextField {
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}
