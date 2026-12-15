import AppKit
@_spi(Backends) import SwiftCrossUI

extension AppKitBackend: BackendFeatures.FileOpenDialogs {
    public func showOpenDialog(
        fileDialogOptions: FileDialogOptions,
        openDialogOptions: OpenDialogOptions,
        window: Window?,
        resultHandler handleResult: @escaping (DialogResult<[URL]>) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.message = fileDialogOptions.title
        panel.prompt = fileDialogOptions.defaultButtonLabel
        panel.directoryURL = fileDialogOptions.initialDirectory
        panel.showsHiddenFiles = fileDialogOptions.showHiddenFiles
        panel.allowsOtherFileTypes = fileDialogOptions.allowOtherContentTypes

        // We filter by file extension with a delegate rather than setting
        // `allowedContentTypes`, because UTTypes created from file extensions
        // don't reliably match files whose extensions differ in case (e.g. a
        // `.TXT` file when the allowed extension is `txt`).
        let allowedExtensions = Set(
            fileDialogOptions.allowedContentTypes
                .flatMap(\.fileExtensions)
                .map { $0.lowercased() }
        )
        let delegate: NSOpenPanelExtensionFilter?
        if allowedExtensions.isEmpty {
            delegate = nil
        } else {
            delegate = NSOpenPanelExtensionFilter(allowedExtensions: allowedExtensions)
            panel.delegate = delegate
        }

        panel.allowsMultipleSelection = openDialogOptions.allowMultipleSelections
        panel.canChooseFiles = openDialogOptions.allowSelectingFiles
        panel.canChooseDirectories = openDialogOptions.allowSelectingDirectories

        let handleResponse: (NSApplication.ModalResponse) -> Void = { response in
            guard response != .continue else {
                return
            }

            // The panel only holds a weak reference to its delegate, so we
            // keep the delegate alive until the panel has been dismissed.
            withExtendedLifetime(delegate) {}

            if response == .OK {
                handleResult(.success(panel.urls))
            } else {
                handleResult(.cancelled)
            }
        }

        if let window {
            panel.beginSheetModal(for: window, completionHandler: handleResponse)
        } else {
            let response = panel.runModal()
            handleResponse(response)
        }
    }
}
