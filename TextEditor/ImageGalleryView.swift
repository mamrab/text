import SwiftUI
import UIKit

struct ImageGalleryView: View {
    let note: Note
    @Environment(\.dismiss) private var dismiss

    private var images: [NoteImage] {
        note.images.sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 4)], spacing: 4) {
                    ForEach(images) { image in
                        NavigationLink(value: image) {
                            Thumbnail(data: image.data)
                        }
                    }
                }
                .padding(4)
            }
            .overlay {
                if images.isEmpty {
                    ContentUnavailableView(
                        "Нет изображений",
                        systemImage: "photo",
                        description: Text("Добавьте фото кнопкой на нижней панели редактора.")
                    )
                }
            }
            .navigationTitle("Изображения")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: NoteImage.self) { image in
                ImageDetailView(image: image)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}

private struct Thumbnail: View {
    let data: Data
    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .task {
                image = await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: 300, height: 300))
            }
    }
}

private struct ImageDetailView: View {
    let image: NoteImage

    var body: some View {
        if let uiImage = UIImage(data: image.data) {
            let picture = Image(uiImage: uiImage)
            picture
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle(image.createdAt.formatted(date: .abbreviated, time: .shortened))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: picture, preview: SharePreview("Изображение", image: picture))
                    }
                }
        } else {
            ContentUnavailableView("Не удалось открыть изображение", systemImage: "exclamationmark.triangle")
        }
    }
}
