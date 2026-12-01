import Foundation

public struct PhotoAssociation: Codable, Equatable, Sendable {
    public var entityID: String
    public var imageID: String
    public init(entityID: String, imageID: String) { self.entityID=entityID; self.imageID=imageID }
}
/// Contains no pantry balances, purchases, meals, consumption or user settings.
public struct PhotoArchiveManifest: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var documentType: String
    public var images: [ImageAsset]
    public var ingredientImages: [PhotoAssociation]
    public var recipeImages: [PhotoAssociation]
    public init(schemaVersion: Int = 1, documentType: String = "photoArchive", images: [ImageAsset], ingredientImages: [PhotoAssociation], recipeImages: [PhotoAssociation]) {
        self.schemaVersion=schemaVersion; self.documentType=documentType; self.images=images; self.ingredientImages=ingredientImages; self.recipeImages=recipeImages
    }
}
public struct PhotoArchivePreview: Equatable, Sendable {
    public var addedImages: Int = 0
    public var ingredientAssignments: Int = 0
    public var recipeAssignments: Int = 0
    public var warnings: [String] = []
    public var isDuplicate: Bool { addedImages == 0 && ingredientAssignments == 0 && recipeAssignments == 0 }
}
public enum PhotoArchive {
    public static func export(state: StoreState) throws -> PhotoArchiveManifest {
        let value=PhotoArchiveManifest(images:state.images, ingredientImages:state.ingredients.compactMap { item in item.imageID.map { PhotoAssociation(entityID:item.id,imageID:$0) } }, recipeImages:state.recipes.compactMap { item in item.imageID.map { PhotoAssociation(entityID:item.id,imageID:$0) } })
        try validate(value); return value
    }
    public static func validate(_ manifest: PhotoArchiveManifest) throws {
        guard manifest.schemaVersion == 1, manifest.documentType == "photoArchive", manifest.images.count <= 2000 else { throw DomainError("Unsupported photo archive manifest") }
        let ids=manifest.images.map(\.id), names=manifest.images.map { $0.fileName.lowercased() }
        guard Set(ids).count == ids.count, Set(names).count == names.count else { throw DomainError("Duplicate photo identifier or filename") }
        for image in manifest.images {
            try identifier(image.id)
            guard image.fileName.count <= 100, image.fileName.range(of:"^[A-Za-z0-9_-]+\\.jpg$",options:.regularExpression) != nil, image.byteCount > 0, image.byteCount <= 12_000_000 else { throw DomainError("Unsafe or oversized photo asset") }
        }
        for associations in [manifest.ingredientImages,manifest.recipeImages] {
            guard associations.count <= 10000, Set(associations.map(\.entityID)).count == associations.count else { throw DomainError("Duplicate photo association") }
            for association in associations { try identifier(association.entityID); guard ids.contains(association.imageID) else { throw DomainError("Photo association references missing image") } }
        }
    }
    private static func identifier(_ value: String) throws {
        guard !value.isEmpty, value.count <= 200, !value.contains(where: { $0.isNewline || $0.asciiValue.map { $0 < 32 } == true }) else { throw DomainError("Invalid photo or entity identifier") }
    }
    public static func preview(manifest: PhotoArchiveManifest, state: StoreState) throws -> PhotoArchivePreview {
        var copy=state; return try merge(manifest:manifest,state:&copy)
    }
    @discardableResult public static func merge(manifest: PhotoArchiveManifest, state: inout StoreState) throws -> PhotoArchivePreview {
        try validate(manifest); var next=state; var preview=PhotoArchivePreview()
        for image in manifest.images {
            if let existing=next.images.first(where: { $0.id == image.id }) {
                guard existing.byteCount == image.byteCount else { throw DomainError("Existing photo identifier has different content size: " + image.id) }
            } else {
                guard !next.images.contains(where: { $0.fileName.lowercased() == image.fileName.lowercased() }) else { throw DomainError("Photo filename collides with another local image") }
                next.images.append(image); preview.addedImages += 1
            }
        }
        for association in manifest.ingredientImages {
            guard let i=next.ingredients.firstIndex(where: { $0.id == association.entityID }) else { preview.warnings.append("Ingredient unavailable for photo: " + association.entityID); continue }
            if let current=next.ingredients[i].imageID, current != association.imageID { throw DomainError("Ingredient already has a different photo: " + association.entityID) }
            if next.ingredients[i].imageID == nil { next.ingredients[i].imageID=association.imageID; preview.ingredientAssignments += 1 }
        }
        for association in manifest.recipeImages {
            guard let i=next.recipes.firstIndex(where: { $0.id == association.entityID }) else { preview.warnings.append("Recipe unavailable for photo: " + association.entityID); continue }
            if let current=next.recipes[i].imageID, current != association.imageID { throw DomainError("Recipe already has a different photo: " + association.entityID) }
            if next.recipes[i].imageID == nil { next.recipes[i].imageID=association.imageID; preview.recipeAssignments += 1 }
        }
        guard next.images.count <= 2000 else { throw DomainError("Merged photo archive exceeds 2000 images") }
        try PlanImporter.validateState(next); state=next; return preview
    }
}
