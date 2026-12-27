import SwiftUI
import PhotosUI

/// Photos of an event. Its host and the families who registered can add their own.
struct EventPhotosSection: View {
    let event: Event
    @Environment(AppState.self) private var state
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var openPhoto: PickedImage?
    @State private var errorMessage: String?

    /// Looks at the event as it is now, because a family can cancel its place while a photo loads.
    private var canAddPhotos: Bool {
        let event = state.latest(event)
        return event.isRegistered || event.isHostedByMe
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            heading
            if !event.photos.isEmpty {
                gallery
            } else if canAddPhotos {
                photoPicker {
                    dashedNotice("Be the first one to share a photo from this event!", symbol: "camera", symbolSize: 26)
                }
                .buttonStyle(.plain)
            } else {
                dashedNotice("Register for this event to share photos.", symbol: "lock", symbolSize: 24)
            }
            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(Theme.secondary)
            }
        }
        .padding(.top, 12)
        .task(id: pickedPhoto) { await addPickedPhoto() }
        .fullScreenCover(item: $openPhoto) { EventPhotoPage(photo: $0) }
    }

    private var heading: some View {
        HStack {
            Text("Photos")
                .scaledFont(23, weight: .bold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            Spacer()
            if canAddPhotos && !event.photos.isEmpty {
                photoPicker {
                    Image(systemName: "plus").frame(width: 44, height: 44)
                }
                .foregroundStyle(Theme.accent)
                .accessibilityLabel("Add an event photo")
            }
        }
    }

    private var gallery: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(event.photos) { photo in
                    Button { openPhoto = photo } label: {
                        photo.image
                            .resizable()
                            .scaledToFill()
                            .frame(width: 150, height: 115)
                            .clipShape(.rect(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("View event photo")
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func dashedNotice(_ text: String, symbol: String, symbolSize: CGFloat) -> some View {
        HStack(spacing: 18) {
            Image(systemName: symbol)
                .scaledFont(symbolSize, weight: .light)
            Text(text)
                .scaledFont(15, maxScale: 1.35)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.secondary)
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 100)
        .overlay {
            RoundedRectangle(cornerRadius: 23)
                .strokeBorder(Theme.cardBorder, style: StrokeStyle(lineWidth: 1.2, dash: [9, 7]))
        }
    }

    private func photoPicker<Content: View>(@ViewBuilder label: () -> Content) -> some View {
        PhotosPicker(selection: $pickedPhoto, matching: .images, label: label)
    }

    private func addPickedPhoto() async {
        guard let pickedPhoto else { return }
        guard let data = try? await pickedPhoto.loadTransferable(type: Data.self) else {
            errorMessage = "This photo couldn’t be loaded. Try another image."
            return
        }
        guard !Task.isCancelled, canAddPhotos else { return }
        if let photo = PickedImage(data: data) { state.addGatherPhoto(photo, to: event.id) }
        errorMessage = nil
    }
}

// MARK: - EventPhotoPage

/// One photo on the whole screen.
private struct EventPhotoPage: View {
    let photo: PickedImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            photo.image
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
                .navigationTitle("Event photo")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
