@_spi(Backends) import SwiftCrossUI
import WinUI

extension WinUIBackend: BackendFeatures.ScrollIntoView {
    public func scrollIntoView(_ widget: Widget) {
        // Wait until the widget has been positioned by the current update.
        runInMainThread { [weak widget] in
            guard let widget else {
                return
            }

            let options = BringIntoViewOptions()
            options.verticalAlignmentRatio = 0
            options.animationDesired = false
            try? widget.startBringIntoView(options)
        }
    }
}
