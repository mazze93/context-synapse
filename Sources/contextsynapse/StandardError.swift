import Foundation

/// Write text to standard error as is. On Linux the C `stderr` global is
/// mutable state, which Swift 6 language mode rejects. A failed write is ignored:
/// exit codes are contractual, and the non-throwing write(_:) would crash instead.
func writeError(_ text: String) {
    try? FileHandle.standardError.write(contentsOf: Data(text.utf8))
}
