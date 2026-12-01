import Foundation
import XCTest
@testable import OpenMealCore

final class PhotoArchiveTests: XCTestCase {
    func fixture() -> StoreState {
        var state=StoreState()
        state.ingredients=[.init(id:"food",name:"Food",imageID:"photo")]
        state.recipes=[.init(id:"recipe",name:"Recipe",imageID:"photo")]
        state.images=[.init(id:"photo",fileName:"photo.jpg",byteCount:123)]
        return state
    }
    func testMappedPhotoArchiveRestoresMatchingIdentitiesWithoutOldInventory() throws {
        let source=fixture(); let manifest=try PhotoArchive.export(state:source)
        var target=StoreState();target.ingredients=[.init(id:"food",name:"Revised food")];target.recipes=[.init(id:"recipe",name:"Revised recipe")]
        target.lots=[.init(id:"new-lot",ingredientID:"food",remainingQuantity:42,confidence:.exact)]
        let before=target;let preview=try PhotoArchive.preview(manifest:manifest,state:target)
        XCTAssertEqual(target,before);XCTAssertEqual(preview.addedImages,1);XCTAssertEqual(preview.ingredientAssignments,1);XCTAssertEqual(preview.recipeAssignments,1)
        _=try PhotoArchive.merge(manifest:manifest,state:&target)
        XCTAssertEqual(target.ingredients[0].id,"food");XCTAssertEqual(target.ingredients[0].name,"Revised food");XCTAssertEqual(target.ingredients[0].imageID,"photo")
        XCTAssertEqual(target.recipes[0].imageID,"photo");XCTAssertEqual(target.lots,before.lots)
        let restored=target;XCTAssertTrue(try PhotoArchive.merge(manifest:manifest,state:&target).isDuplicate);XCTAssertEqual(target,restored)
    }
    func testExistingPhotoMappingAndImageIdentityCollisionsRejectAtomically() throws {
        let manifest=try PhotoArchive.export(state:fixture());var target=fixture();target.ingredients[0].imageID="different"
        let before=target;XCTAssertThrowsError(try PhotoArchive.merge(manifest:manifest,state:&target));XCTAssertEqual(target,before)
        target=fixture();target.images[0].byteCount=999;XCTAssertThrowsError(try PhotoArchive.merge(manifest:manifest,state:&target))
        target=fixture();target.images[0].fileName="restored-copy.jpg"
        XCTAssertTrue(try PhotoArchive.merge(manifest:manifest,state:&target).isDuplicate);XCTAssertEqual(target.images[0].fileName,"restored-copy.jpg")
    }
    func testMissingEntitiesAreReportedWithoutCreatingDefinitions() throws {
        let manifest=try PhotoArchive.export(state:fixture());var target=StoreState()
        let preview=try PhotoArchive.merge(manifest:manifest,state:&target)
        XCTAssertEqual(preview.warnings.count,2);XCTAssertTrue(target.ingredients.isEmpty);XCTAssertTrue(target.recipes.isEmpty)
        XCTAssertEqual(target.images.map(\.id),["photo"])
    }
    func testUnsafeDuplicateAndDanglingManifestsReject() throws {
        let source=try PhotoArchive.export(state:fixture())
        var invalid=source;invalid.images.append(invalid.images[0]);XCTAssertThrowsError(try PhotoArchive.validate(invalid))
        invalid=source;invalid.images[0].fileName="../escape.jpg";XCTAssertThrowsError(try PhotoArchive.validate(invalid))
        invalid=source;invalid.ingredientImages.append(invalid.ingredientImages[0]);XCTAssertThrowsError(try PhotoArchive.validate(invalid))
        invalid=source;invalid.ingredientImages[0].imageID="absent";XCTAssertThrowsError(try PhotoArchive.validate(invalid))
        invalid=source;invalid.schemaVersion=2;XCTAssertThrowsError(try PhotoArchive.validate(invalid))
        invalid=source;invalid.documentType="backup";XCTAssertThrowsError(try PhotoArchive.validate(invalid))
    }
    func testArchiveCodableRoundTripContainsOnlyPhotosAndMappings() throws {
        let manifest=try PhotoArchive.export(state:fixture());let data=try CoreJSON.encoder().encode(manifest)
        XCTAssertEqual(try CoreJSON.decoder().decode(PhotoArchiveManifest.self,from:data),manifest)
        let object=try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        XCTAssertEqual(Set(object.keys),Set(["schemaVersion","documentType","images","ingredientImages","recipeImages"]))
    }
}
