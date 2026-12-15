import CGtk3
import Foundation
import Gtk3
@_spi(Backends) import SwiftCrossUI

extension Gtk3Backend: BackendFeatures.FileOpenDialogs {
    public func showOpenDialog(
        fileDialogOptions: FileDialogOptions,
        openDialogOptions: OpenDialogOptions,
        window: Window?,
        resultHandler handleResult: @escaping (DialogResult<[URL]>) -> Void
    ) {
        showFileChooserDialog(
            fileDialogOptions: fileDialogOptions,
            action: .open,
            configure: { chooser in
                chooser.selectMultiple = openDialogOptions.allowMultipleSelections

                let allowedContentTypes = fileDialogOptions.allowedContentTypes
                if !allowedContentTypes.isEmpty {
                    // The file chooser takes ownership of the filter's
                    // floating reference.
                    let filter = gtk_file_filter_new()
                    gtk_file_filter_set_name(
                        filter,
                        allowedContentTypes.map(\.name).joined(separator: ", ")
                    )
                    for fileExtension in allowedContentTypes.flatMap(\.fileExtensions) {
                        gtk_file_filter_add_pattern(
                            filter,
                            Self.caseInsensitiveGlobPattern(forExtension: fileExtension)
                        )
                    }
                    gtk_file_chooser_add_filter(chooser.opaquePointer, filter)
                }
            },
            window: window,
            resultHandler: handleResult
        )
    }
}

extension Gtk3Backend {
    /// Creates a glob pattern matching files with the given extension,
    /// ignoring case.
    ///
    /// Gtk 3 file filter patterns are case-sensitive (except on Windows), and
    /// `gtk_file_filter_add_suffix` is only available from Gtk 4.4, so each
    /// letter is matched with a bracket expression instead (`txt` becomes
    /// `*.[tT][xX][tT]`).
    ///
    /// - Parameter fileExtension: A file extension, without the leading period.
    /// - Returns: The glob pattern.
    static func caseInsensitiveGlobPattern(forExtension fileExtension: String) -> String {
        var pattern = "*."
        for character in fileExtension {
            let lowercase = character.lowercased()
            let uppercase = character.uppercased()
            if lowercase == uppercase {
                pattern.append(character)
            } else {
                pattern += "[\(lowercase)\(uppercase)]"
            }
        }
        return pattern
    }
}
