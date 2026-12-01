import Foundation
import UniformTypeIdentifiers
import OpenMealCore

extension UTType {
    static var openMealPhotos: UTType { UTType(exportedAs:"app.openmeal.photos",conformingTo:.package) }
}

/// A photo source never applies the inventory/history in an older full backup.
enum MappedPhotos {
    struct Validated {
        var manifest: PhotoArchiveManifest
        var bytesByImageID: [String:Data]
    }
    static func create(state: StoreState) throws -> FileWrapper {
        let manifest=try PhotoArchive.export(state:state)
        let data=try CoreJSON.encoder().encode(manifest)
        var files=["manifest.json":FileWrapper(regularFileWithContents:data)];var total=data.count
        for asset in manifest.images {
            let bytes=try Data(contentsOf:LocalImages.url(asset));_=try LocalImages.validated(bytes)
            guard bytes.count == asset.byteCount else { throw DomainError("Photo changed: " + asset.id) }
            total += bytes.count;guard total <= 250_000_000 else { throw DomainError("Photo archive exceeds 250 MB") }
            files[asset.fileName]=FileWrapper(regularFileWithContents:bytes)
        }
        return FileWrapper(directoryWithFileWrappers:files)
    }
    static func validate(url: URL) throws -> Validated {
        let keys:Set<URLResourceKey>=[.isDirectoryKey,.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]
        let root=try url.resourceValues(forKeys:keys)
        guard root.isDirectory == true, root.isSymbolicLink != true,
              let entries=FileManager.default.enumerator(at:url,includingPropertiesForKeys:Array(keys),options:[],errorHandler:{ _,_ in false }) else { throw DomainError("Choose an openMeal photo archive or photo-inclusive backup package") }
        var count=0;var total=0
        for case let file as URL in entries {
            let values=try file.resourceValues(forKeys:keys);count += 1
            guard count <= 2001,values.isRegularFile == true,values.isSymbolicLink != true,values.isDirectory != true,file.deletingLastPathComponent().standardizedFileURL == url.standardizedFileURL,
                  file.lastPathComponent == "manifest.json" || LocalImages.safeName(file.lastPathComponent) else { throw DomainError("Unsafe photo archive entry") }
            let size=values.fileSize ?? Int.max
            guard size <= (file.lastPathComponent == "manifest.json" ? 25_000_000:12_000_000),size <= 250_000_000-total else { throw DomainError("Photo archive exceeds size limits") };total += size
        }
        return try validate(FileWrapper(url:url,options:.immediate))
    }
    static func validate(_ wrapper: FileWrapper) throws -> Validated {
        guard wrapper.isDirectory,let files=wrapper.fileWrappers,files.count <= 2001,
              let manifestFile=files["manifest.json"],manifestFile.isRegularFile,!manifestFile.isSymbolicLink,
              let data=manifestFile.regularFileContents,data.count <= 25_000_000 else { throw DomainError("Invalid photo archive package") }
        let object=try JSONSerialization.jsonObject(with:data) as? [String:Any]
        if object?["documentType"] as? String == "backup" {
            let full=try PhotoBackup.validate(wrapper)
            return Validated(manifest:try PhotoArchive.export(state:full.state),bytesByImageID:Dictionary(uniqueKeysWithValues:full.photos.map { ($0.key.id,$0.value) }))
        }
        let manifest=try CoreJSON.decoder().decode(PhotoArchiveManifest.self,from:data);try PhotoArchive.validate(manifest)
        guard files.count == manifest.images.count+1 else { throw DomainError("Photo archive contains unexpected files") }
        var bytesByImageID:[String:Data]=[:];var total=data.count
        for asset in manifest.images {
            guard let file=files[asset.fileName],file.isRegularFile,!file.isSymbolicLink,let bytes=file.regularFileContents,bytes.count == asset.byteCount else { throw DomainError("Missing or changed photo: " + asset.id) }
            _=try LocalImages.validated(bytes);total += bytes.count
            guard total <= 250_000_000 else { throw DomainError("Photo archive exceeds 250 MB") }
            bytesByImageID[asset.id]=bytes
        }
        return Validated(manifest:manifest,bytesByImageID:bytesByImageID)
    }
    /// Uses only bytes with matching image IDs; the replacement remains the sole source of balances/history/mappings.
    static func combine(replacement: StoreState, source: Validated) throws -> PhotoBackup.Validated {
        try PlanImporter.validateState(replacement)
        let manifestBytes=try DocumentExporter.backup(state:replacement)
        guard replacement.images.count <= 2000,manifestBytes.count <= 25_000_000 else { throw DomainError("Combined backup exceeds manifest limits") }
        var photos:[ImageAsset:Data]=[:];var total=manifestBytes.count
        for asset in replacement.images {
            let bytes:Data
            if let supplied=source.bytesByImageID[asset.id] {
                guard source.manifest.images.first(where: { $0.id == asset.id })?.byteCount == asset.byteCount else { throw DomainError("Clean snapshot and photo source disagree: " + asset.id) }
                bytes=supplied
            } else { bytes=try Data(contentsOf:LocalImages.url(asset)) }
            _=try LocalImages.validated(bytes)
            guard bytes.count == asset.byteCount else { throw DomainError("Photo size differs from clean snapshot: " + asset.id) }
            total += bytes.count;guard total <= 250_000_000 else { throw DomainError("Combined backup exceeds 250 MB") }
            photos[asset]=bytes
        }
        return PhotoBackup.Validated(state:replacement,photos:photos)
    }
    @MainActor static func merge(_ source: Validated, store: AppStore) throws {
        var next=store.state;_=try PhotoArchive.merge(manifest:source.manifest,state:&next)
        var staged:[URL]=[]
        do {
            try FileManager.default.createDirectory(at:LocalImages.directory,withIntermediateDirectories:true)
            for asset in source.manifest.images {
                guard let bytes=source.bytesByImageID[asset.id],let i=next.images.firstIndex(where: { $0.id == asset.id }) else { throw DomainError("Missing photo data") }
                if let existing=store.state.images.first(where: { $0.id == asset.id }),let url=try? LocalImages.url(existing),FileManager.default.fileExists(atPath:url.path) {
                    let current=try Data(contentsOf:url)
                    guard current == bytes else { throw DomainError("Existing photo identifier contains different bytes: " + asset.id) }
                    continue
                }
                let filename=UUID().uuidString+".jpg";let url=LocalImages.directory.appendingPathComponent(filename)
                try bytes.write(to:url,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication]);staged.append(url)
                next.images[i].fileName=filename
            }
            if next != store.state { let replacement=next;try store.transaction { $0=replacement } }
            ThumbnailCache.cache.removeAllObjects()
        } catch { for url in staged { try? FileManager.default.removeItem(at:url) };throw error }
    }
}
