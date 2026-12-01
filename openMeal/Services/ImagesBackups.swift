import Foundation
import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit
import ImageIO
import AVFoundation
import OpenMealCore

enum LocalImages {
    static var directory: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("FoodImages", isDirectory: true) }
    static func safeName(_ name: String) -> Bool { !name.isEmpty && name.count <= 100 && name.range(of: "^[A-Za-z0-9_-]+\\.jpg$", options: .regularExpression) != nil }
    static func url(_ asset: ImageAsset) throws -> URL { guard safeName(asset.fileName) else { throw DomainError("Unsafe photo filename.") }; return directory.appendingPathComponent(asset.fileName) }
    static func validated(_ data: Data) throws -> UIImage {
        guard !data.isEmpty, data.count <= 12_000_000, let image = UIImage(data: data), image.size.width > 0, image.size.height > 0, image.size.width <= 16000, image.size.height <= 16000 else { throw DomainError("Photo is corrupt, oversized, or unsupported.") }
        return image
    }
    static func store(_ data: Data) throws -> ImageAsset {
        _ = try validated(data)
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary), let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 1600, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { throw DomainError("Could not resize photo.") }
        let resized = UIImage(cgImage: thumbnail)
        guard let jpeg = resized.jpegData(compressionQuality: 0.82) else { throw DomainError("Could not encode photo.") }
        let id = UUID().uuidString; let asset = ImageAsset(id: id, fileName: id + ".jpg", byteCount: jpeg.count)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try jpeg.write(to: url(asset), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return asset
    }
}

@MainActor enum ThumbnailCache {
    static let cache: NSCache<NSString, UIImage> = { let cache = NSCache<NSString, UIImage>(); cache.totalCostLimit = 24 * 1024 * 1024; return cache }()
    static func image(_ asset: ImageAsset) -> UIImage? {
        if let image = cache.object(forKey: asset.fileName as NSString) { return image }
        guard let url = try? LocalImages.url(asset), let source = CGImageSourceCreateWithURL(url as CFURL, nil), let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 400, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) else { return nil }
        let image = UIImage(cgImage: thumbnail); cache.setObject(image, forKey: asset.fileName as NSString, cost: thumbnail.bytesPerRow * thumbnail.height); return image
    }
}

struct FoodImage: View {
    @Environment(AppStore.self) private var store
    let imageID: String?
    let symbol: String
    var body: some View {
        Group {
            if let imageID, let asset = store.state.images.first(where: { $0.id == imageID }), let image = ThumbnailCache.image(asset) { Image(uiImage: image).resizable().scaledToFill() }
            else { ZStack { Color(.secondarySystemGroupedBackground); Image(systemName: symbol).font(.title2).foregroundStyle(.secondary) } }
        }.clipped().accessibilityHidden(true)
    }
}

struct PhotoField: View {
    @Environment(AppStore.self) private var store
    @Binding var imageID: String?
    let symbol: String
    @State private var selected: PhotosPickerItem?
    @State private var loading = false
    @State private var camera = false
    @State private var viewing = false
    var body: some View {
        HStack {
            Button { viewing = true } label: { FoodImage(imageID: imageID, symbol: symbol).frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 8)) }.buttonStyle(.plain).disabled(imageID == nil).accessibilityLabel("View full photo")
            PhotosPicker(selection: $selected, matching: .images) { Label(loading ? "Loading photo…" : "Choose photo", systemImage: "photo") }.disabled(loading)
            if imageID != nil { Button("Remove", role: .destructive) { imageID = nil }.buttonStyle(.borderless) }
        }.frame(minHeight: 64)
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            Button("Take photo", systemImage: "camera") { Task { let authorized = await AVCaptureDevice.requestAccess(for: .video); if authorized { camera = true } else { store.error = "Camera permission is denied. Enable Camera for openMeal in iOS Settings, or choose a photo from the library." } } }
                .sheet(isPresented: $camera) { CameraCapture { image in camera = false; do { guard let data = image.jpegData(compressionQuality: 0.85) else { throw DomainError("Could not encode camera photo.") }; let asset = try LocalImages.store(data); if store.commit({ $0.images.append(asset) }) { imageID = asset.id } } catch { store.error = error.localizedDescription } } }
        }
        Color.clear.frame(height: 0).fullScreenCover(isPresented: $viewing) { FullPhotoView(imageID: imageID) }.onChange(of: selected) { _, item in
            guard let item else { return }; loading = true
            Task { @MainActor in
                defer { loading = false }
                do { guard let data = try await item.loadTransferable(type: Data.self) else { throw DomainError("Photo could not be loaded. Choose a local image.") }; let asset = try LocalImages.store(data); if store.commit({ $0.images.append(asset) }) { imageID = asset.id } }
                catch { store.error = error.localizedDescription }
            }
        }
    }
}

struct FullPhotoView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let imageID: String?
    var body: some View { NavigationStack { Group { if let asset = store.state.images.first(where: { $0.id == imageID }), let url = try? LocalImages.url(asset), let image = UIImage(contentsOfFile: url.path) { ScrollView([.horizontal, .vertical]) { Image(uiImage: image).resizable().scaledToFit().containerRelativeFrame(.horizontal) } } else { ContentUnavailableView("Photo unavailable", systemImage: "photo") } }.navigationTitle("Photo").toolbar { Button("Done") { dismiss() } } } }
}
struct CameraCapture: UIViewControllerRepresentable {
    var selected: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }
    func makeUIViewController(context: Context) -> UIImagePickerController { let controller = UIImagePickerController(); controller.sourceType = .camera; controller.delegate = context.coordinator; return controller }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraCapture
        init(parent: CameraCapture) { self.parent = parent }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { if let image = info[.originalImage] as? UIImage { parent.selected(image) } else { parent.dismiss() } }
    }
}

extension UTType {
    static var openMealBackup: UTType { UTType(exportedAs: "app.openmeal.backup", conformingTo: .package) }
}

struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .openMealBackup, .openMealPhotos] }
    var wrapper: FileWrapper
    init(data: Data) { wrapper = FileWrapper(regularFileWithContents: data) }
    init(wrapper: FileWrapper) { self.wrapper = wrapper }
    init(configuration: ReadConfiguration) throws { wrapper = configuration.file }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { wrapper }
}

enum PhotoBackup {
    static func validate(url: URL) throws -> Validated {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        guard let entries = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys, options: [], errorHandler: { _, _ in false }) else { throw DomainError("Could not inspect backup package.") }
        var count = 0; var total = 0
        for case let file as URL in entries {
            let attributes = try file.resourceValues(forKeys: Set(keys)); count += 1
            guard count <= 2001, attributes.isRegularFile == true, attributes.isDirectory != true, attributes.isSymbolicLink != true, file.deletingLastPathComponent().standardizedFileURL == url.standardizedFileURL, file.lastPathComponent == "manifest.json" || LocalImages.safeName(file.lastPathComponent) else { throw DomainError("Backup contains an unsafe or unsupported entry.") }
            let size = attributes.fileSize ?? Int.max
            guard size <= (file.lastPathComponent == "manifest.json" ? 25_000_000 : 12_000_000), size <= 250_000_000 - total else { throw DomainError("Backup exceeds size limits.") }; total += size
        }
        return try validate(FileWrapper(url: url, options: .immediate))
    }
    /// File packages contain JSON plus flat bounded JPEG entries, never URLs or symlinks.
    static func create(state: StoreState) throws -> FileWrapper {
        let manifest = try DocumentExporter.backup(state: state)
        var files: [String: FileWrapper] = ["manifest.json": FileWrapper(regularFileWithContents: manifest)]
        var total = manifest.count
        for asset in state.images {
            let data = try Data(contentsOf: LocalImages.url(asset)); _ = try LocalImages.validated(data)
            guard data.count == asset.byteCount else { throw DomainError("Photo size changed: \(asset.fileName).") }
            total += data.count
            guard total <= 250_000_000, files[asset.fileName] == nil else { throw DomainError("Backup exceeds 250 MB or has duplicate filenames.") }
            files[asset.fileName] = FileWrapper(regularFileWithContents: data)
        }
        return FileWrapper(directoryWithFileWrappers: files)
    }
    struct Validated { var state: StoreState; var photos: [ImageAsset: Data] }
    static func validate(_ wrapper: FileWrapper) throws -> Validated {
        guard wrapper.isDirectory, let files = wrapper.fileWrappers, files.count <= 2001, let manifest = files["manifest.json"], manifest.isRegularFile, let data = manifest.regularFileContents, data.count <= 25_000_000 else { throw DomainError("Invalid photo backup package.") }
        let state = try DocumentExporter.restore(data: data)
        guard files.count == state.images.count + 1 else { throw DomainError("Backup contains unexpected files.") }
        var photos: [ImageAsset: Data] = [:]; var total = data.count; var names = Set<String>()
        for asset in state.images {
            guard LocalImages.safeName(asset.fileName), names.insert(asset.fileName).inserted, let file = files[asset.fileName], file.isRegularFile, !file.isSymbolicLink, let bytes = file.regularFileContents, bytes.count == asset.byteCount else { throw DomainError("Missing, unsafe, or changed photo: \(asset.fileName).") }
            _ = try LocalImages.validated(bytes); total += bytes.count
            guard total <= 250_000_000 else { throw DomainError("Backup exceeds 250 MB.") }; photos[asset] = bytes
        }
        return Validated(state: state, photos: photos)
    }
    @MainActor static func restore(_ validated: Validated, store: AppStore) throws {
        // Copy-on-write photo names prevent failed restore from overwriting current images.
        var replacement = validated.state
        var staged: [URL] = []
        do {
            try FileManager.default.createDirectory(at: LocalImages.directory, withIntermediateDirectories: true)
            for (asset, data) in validated.photos {
                let filename = UUID().uuidString + ".jpg"
                let url = LocalImages.directory.appendingPathComponent(filename)
                try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]); staged.append(url)
                if let i = replacement.images.firstIndex(where: { $0.id == asset.id }) { replacement.images[i].fileName = filename }
            }
            try store.restore(replacement)
        } catch { for url in staged { try? FileManager.default.removeItem(at: url) }; throw error }
    }
}

// ImageAsset identity is stable; hashing is kept in the Apple adapter only.
extension ImageAsset: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id); hasher.combine(fileName); hasher.combine(byteCount) }
}

struct ShareSheet: UIViewControllerRepresentable {
    let urls: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: urls, applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
