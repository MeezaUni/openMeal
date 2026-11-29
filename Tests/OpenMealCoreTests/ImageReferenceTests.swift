import XCTest
@testable import OpenMealCore

final class ImageReferenceTests: XCTestCase {
    func testCleanupProtectsCurrentArchivedAndUndoSnapshotPhotos() {
        var state=StoreState()
        state.ingredients=[.init(name:"Archived",imageID:"ingredient",archived:true)]
        state.recipes=[.init(id:"r",name:"Recipe",imageID:"recipe")]
        state.batches=[.init(name:"Batch",recipeSnapshot:.init(name:"Snapshot",imageID:"snapshot"),actualIngredients:[],imageID:"batch")]
        let old=PreparedBatch(name:"Old",recipeSnapshot:.init(name:"Old recipe",imageID:"old-recipe"),actualIngredients:[],imageID:"old-batch")
        let after=PreparedBatch(name:"After",actualIngredients:[],imageID:"after-batch")
        state.receipts=[.init(id:"operation",fingerprint:"fixture",reversedBy:"undo",undo:.init(batchesBefore:[old],batchesAfter:[after]))]
        let protected=["ingredient","recipe","snapshot","batch","old-recipe","old-batch","after-batch"]
        state.images=(protected+["unused"]).map{.init(id:$0,fileName:$0+".jpg",byteCount:10)}
        let before=state
        XCTAssertEqual(ImageReferences.unusedAssets(in:state).map(\.id),["unused"])
        XCTAssertEqual(ImageReferences.referencedIDs(in:state),Set(protected))
        XCTAssertEqual(state,before)
    }
    func testCleanupDoesNotDeleteReferencedFileThroughAnUnreferencedAlias() {
        var state=StoreState()
        state.ingredients=[.init(name:"Photo",imageID:"used")]
        state.images=[.init(id:"used",fileName:"same.jpg",byteCount:10),.init(id:"alias",fileName:"SAME.jpg",byteCount:10),.init(id:"free",fileName:"free.jpg",byteCount:10)]
        XCTAssertEqual(ImageReferences.unusedAssets(in:state).map(\.id),["free"])
    }
}
