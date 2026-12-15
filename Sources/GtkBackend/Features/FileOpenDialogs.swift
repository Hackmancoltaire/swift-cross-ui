import CGtk
import Foundation
import Gtk
@_spi(Backends) import SwiftCrossUI

extension GtkBackend: BackendFeatures.FileOpenDialogs {
    public func showOpenDialog(
        fileDialogOptions: FileDialogOptions,
        openDialogOptions: OpenDialogOptions,
        window: Window?,
        resultHandler handleResult: @escaping (DialogResult<[URL]>) -> Void
    ) {
        // See FileSaveDialogs feature implementation
        showFileChooserDialog(
            fileDialogOptions: fileDialogOptions,
            action: .open,
            configure: { chooser in
                chooser.selectMultiple = openDialogOptions.allowMultipleSelections

                let allowedContentTypes = fileDialogOptions.allowedContentTypes
                if !allowedContentTypes.isEmpty {
                    let filter = gtk_file_filter_new()
                    gtk_file_filter_set_name(
                        filter,
                        allowedContentTypes.map(\.name).joined(separator: ", ")
                    )
                    // Suffixes are matched case-insensitively.
                    for fileExtension in allowedContentTypes.flatMap(\.fileExtensions) {
                        gtk_file_filter_add_suffix(filter, fileExtension)
                    }
                    gtk_file_chooser_add_filter(chooser.opaquePointer, filter)
                    // The file chooser holds its own reference to the filter.
                    g_object_unref(UnsafeMutableRawPointer(filter))
                }
            },
            window: window ?? windows[0],
            resultHandler: handleResult
        )
    }
}
