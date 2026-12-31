import Foundation

/// Write text to standard error as is. On Linux the C `stderr` global is
/// mutable state, which Swift 6 language mode rejects.
func writeError(_ text: String) {
    FileHandle.standardError.write(Data(text.utf8))
}
