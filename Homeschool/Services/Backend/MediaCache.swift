import Foundation

/// Pictures downloaded from the server, kept in the Caches folder so each downloads once. iOS may clear the folder
/// when space runs low; the app then downloads again.
enum MediaCache {
    private static var folder: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("server-media", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func file(for key: String) -> URL {
        folder.appendingPathComponent(key.replacingOccurrences(of: "/", with: "_"))
    }

    static func data(for key: String) -> Data? { try? Data(contentsOf: file(for: key)) }

    static func store(_ data: Data, for key: String) { try? data.write(to: file(for: key), options: .atomic) }
}
