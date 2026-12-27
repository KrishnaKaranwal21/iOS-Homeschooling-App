import SwiftUI

/// The picture of an event: the host's own photo, else one from the asset catalog, else a drawn poster.
/// The caller sets the size.
struct EventCover: View {
    let event: Event

    var body: some View {
        Color.clear
            .overlay { picture }
            .clipped()
    }

    @ViewBuilder private var picture: some View {
        if let photo = event.coverImage {
            photo.image.resizable().scaledToFill()
        } else if let name = event.coverName, let image = UIImage(named: name) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            EventPoster(event: event)
        }
    }
}
