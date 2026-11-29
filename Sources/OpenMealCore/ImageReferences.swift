import Foundation

public enum ImageReferences {
    /// Historical and undo snapshots retain their photographs even after edits.
    public static func referencedIDs(in state: StoreState) -> Set<String> {
        var ids=Set(state.ingredients.compactMap(\.imageID)+state.recipes.compactMap(\.imageID))
        let historical=state.receipts.flatMap { ($0.undo?.batchesBefore ?? []) + ($0.undo?.batchesAfter ?? []) }
        for batch in state.batches+historical {
            if let id=batch.imageID { ids.insert(id) }
            if let id=batch.recipeSnapshot?.imageID { ids.insert(id) }
        }
        return ids
    }
    public static func unusedAssets(in state: StoreState) -> [ImageAsset] {
        let ids=referencedIDs(in:state)
        // Imported manifests may alias one filename through different asset IDs.
        // Never remove bytes still referenced through any such alias.
        let protectedFiles=Set(state.images.filter{ids.contains($0.id)}.map{$0.fileName.lowercased()})
        return state.images.filter{!ids.contains($0.id) && !protectedFiles.contains($0.fileName.lowercased())}
    }
}
