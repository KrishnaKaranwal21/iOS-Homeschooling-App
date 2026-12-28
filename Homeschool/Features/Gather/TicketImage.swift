import SwiftUI
import UniformTypeIdentifiers

/// A picture of a ticket, for the share sheet and for saving it as a file.
struct TicketImage {
    /// The picture as a PNG file.
    let data: Data

    init(data: Data) { self.data = data }

    /// Draws the ticket at a fixed width and text size, so the picture is the same on every phone.
    init?(of ticket: some View) {
        let page = ticket
            .frame(width: 390)
            .padding(20)
            .background(Theme.background)
            .environment(\.colorScheme, .light)
            .environment(\.dynamicTypeSize, .large)
        let renderer = ImageRenderer(content: page)
        renderer.scale = 3
        guard let data = renderer.uiImage?.pngData() else { return nil }
        self.data = data
    }
}

extension TicketImage: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.data }
    }
}

extension TicketImage: FileDocument {
    static var readableContentTypes: [UTType] { [.png] }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
