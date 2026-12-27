import SwiftUI
import MapKit
import PhotosUI
import EventKitUI

// MARK: - EventPhotosSection

struct EventPhotosSection: View {
    let event: Event

    @Environment(AppState.self) private var state
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var preview: PickedImage?
    @State private var errorMessage: String?

    private var currentEvent: Event {
        state.latest(event)
    }

    private var photos: [PickedImage] {
        currentEvent.photos
    }

    private var canAddPhotos: Bool {
        currentEvent.isRegistered || currentEvent.isHostedByMe
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("Photos")
                    .scaledFont(23, weight: .bold, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)

                Spacer()

                if canAddPhotos && !photos.isEmpty {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Image(systemName: "plus")
                            .frame(width: 44, height: 44)
                    }
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Add an event photo")
                }
            }

            if photos.isEmpty {
                if canAddPhotos {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        HStack(spacing: 18) {
                            Image(systemName: "camera")
                                .scaledFont(26, weight: .light)

                            Text("Be the first one to share a photo from this event!")
                                .scaledFont(15, maxScale: 1.35)
                                .multilineTextAlignment(.leading)

                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Theme.secondary)
                        .padding(22)
                        .frame(maxWidth: .infinity, minHeight: 100)
                        .overlay {
                            RoundedRectangle(cornerRadius: 23)
                                .strokeBorder(
                                    Theme.cardBorder,
                                    style: StrokeStyle(
                                        lineWidth: 1.2,
                                        dash: [9, 7]
                                    )
                                )
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    HStack(spacing: 18) {
                        Image(systemName: "lock")
                            .scaledFont(24, weight: .light)

                        Text("Register for this event to share photos.")
                            .scaledFont(15, maxScale: 1.35)
                            .multilineTextAlignment(.leading)

                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.secondary)
                    .padding(22)
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .overlay {
                        RoundedRectangle(cornerRadius: 23)
                            .strokeBorder(
                                Theme.cardBorder,
                                style: StrokeStyle(
                                    lineWidth: 1.2,
                                    dash: [9, 7]
                                )
                            )
                    }
                }
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(photos) { photo in
                            Button {
                                preview = photo
                            } label: {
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

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(.top, 12)
        .task(id: selectedPhoto) {
            guard let selectedPhoto else { return }

            do {
                guard let image = try await selectedPhoto.loadTransferable(type: Data.self) else {
                    errorMessage = "This photo couldn’t be loaded. Try another image."
                    return
                }

                guard !Task.isCancelled, canAddPhotos else { return }

                if let photo = PickedImage(data: image) {
                    state.addGatherPhoto(photo, to: event.id)
                }

                errorMessage = nil
            } catch {
                errorMessage = "This photo couldn’t be loaded. Try another image."
            }
        }
        .fullScreenCover(item: $preview) { photo in
            NavigationStack {
                photo.image
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background)
                    .navigationTitle("Event photo")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") {
                                preview = nil
                            }
                        }
                    }
            }
        }
    }
}

// MARK: - HostQuestionRow

/// One family question in the host's inbox: shows the question, and lets the host answer it.
struct HostQuestionRow: View {
    let question: EventQuestion
    let onAnswer: (_ answer: String, _ addToFAQs: Bool) -> Void

    @State private var answer = ""
    @State private var addToFAQs = true

    private var canSend: Bool { !answer.isBlank }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: question.isAnswered ? "checkmark.circle.fill" : "questionmark.bubble.fill")
                    .foregroundStyle(question.isAnswered ? Theme.tabSelected : Color(hex: 0xE5737A))
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(question.text)
                        .rowTitle()
                        .multilineTextAlignment(.leading)
                    Text("\(question.asker) · \(question.date.formatted(.relative(presentation: .named)))")
                        .rowDetail()
                }
            }

            if let reply = question.answer {
                Text(reply)
                    .rowDetail()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Theme.lilac, in: .rect(cornerRadius: 16))
            } else {
                TextField("Write your answer", text: $answer, axis: .vertical)
                    .lineLimit(2...5)
                    .scaledFont(16, maxScale: 1.3)
                    .gatherField()

                Toggle("Add to this event’s FAQs", isOn: $addToFAQs)
                    .scaledFont(15, maxScale: 1.3)
                    .tint(Theme.tabSelected)

                Button("Send answer") {
                    guard canSend else { return }
                    onAnswer(answer, addToFAQs)
                }
                .buttonStyle(.primaryHomeschool(isDimmed: !canSend))
            }
        }
        .padding(.vertical, 14)
    }
}

// MARK: - EventAttendButtonStyle

struct EventAttendButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaledFont(17, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(Color(hex: 0xFFFFFF))
            .frame(minWidth: 100, minHeight: 46).padding(.horizontal, 16)
            .background(LinearGradient(colors: [Color(hex: 0x2A2A2D), Color(hex: 0x1B1D1C)], startPoint: .top, endPoint: .bottom), in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
