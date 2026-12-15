import AppKit

/// An open panel delegate that only enables files with one of a set of
/// extensions. Directories are always enabled so that the user can navigate
/// into them.
final class NSOpenPanelExtensionFilter: NSObject, NSOpenSavePanelDelegate {
    /// The allowed file extensions, lowercased.
    let allowedExtensions: Set<String>

    /// Creates a filter.
    ///
    /// - Parameter allowedExtensions: The allowed file extensions, lowercased.
    init(allowedExtensions: Set<String>) {
        self.allowedExtensions = allowedExtensions
    }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory
        if isDirectory == true {
            return true
        }
        return allowedExtensions.contains(url.pathExtension.lowercased())
    }
}
