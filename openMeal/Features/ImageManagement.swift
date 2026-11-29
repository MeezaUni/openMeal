import SwiftUI
import OpenMealCore

struct ImageManagementView: View {
    @Environment(AppStore.self) private var store
    @State private var confirmCleanup = false
    @State private var selected: ImageAsset?
    private var unused: [ImageAsset] { ImageReferences.unusedAssets(in: store.state) }
    var body: some View {
        let referenced = ImageReferences.referencedIDs(in: store.state)
        return List {
            Section("Local photo storage") {
                LabeledContent("Photos", value: "\(store.state.images.count)")
                LabeledContent("Recorded size", value: ByteCountFormatter.string(fromByteCount: Int64(store.state.images.reduce(0) { $0 + $1.byteCount }), countStyle: .file))
                Text("Current records, archived items, preparation history and undo snapshots keep their photos.").font(.caption).foregroundStyle(.secondary)
                NavigationLink("Create a backup", destination: DocumentsView())
            }
            Section("Unused photos") {
                Text("\(unused.count) photos can be removed. This includes photos from cancelled drafts.").font(.subheadline)
                Button("Remove unused photos…", role: .destructive) { confirmCleanup = true }.disabled(unused.isEmpty)
            }
            Section("Photos") {
                ForEach(store.state.images) { asset in
                    Button { selected = asset } label: {
                        HStack {
                            FoodImage(imageID: asset.id, symbol: "photo").frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(referenced.contains(asset.id) ? "In use or retained for history" : "Unused")
                                Text(ByteCountFormatter.string(fromByteCount: Int64(asset.byteCount), countStyle: .file)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }.tint(.primary)
                }
            }
        }.navigationTitle("Images").operationErrors()
            .fullScreenCover(item: $selected) { FullPhotoView(imageID: $0.id) }
            .confirmationDialog("Remove unused local photos?", isPresented: $confirmCleanup, titleVisibility: .visible) {
                Button("Remove unused photos", role: .destructive) { cleanup() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Photos used by current records or historical snapshots are retained. Make a backup first if you want to keep unused originals.") }
    }
    private func cleanup() {
        let candidates = unused
        let ids = Set(candidates.map(\.id))
        guard store.commit({ state in
            guard Set(ImageReferences.unusedAssets(in: state).map(\.id)) == ids else { throw DomainError("Photo references changed. Review unused photos again.") }
            state.images.removeAll { ids.contains($0.id) }
        }) else { return }
        var failures = 0
        for asset in candidates {
            do { let url = try LocalImages.url(asset); if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) } }
            catch { failures += 1 }
        }
        ThumbnailCache.cache.removeAllObjects()
        if failures > 0 { store.error = "Photo references were updated, but \(failures) unused files could not be removed from storage." }
    }
}
