import Foundation

nonisolated extension Sequence<UInt8> {
    /// Each byte as two characters, for example "0aff00".
    var hexText: String { map { String(format: "%02x", $0) }.joined() }
}
