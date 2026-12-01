import XCTest
import SwiftData
import UIKit
import OpenMealCore
@testable import openMeal

@MainActor final class PhotoArchivePersistenceTests: XCTestCase {
    private func source() throws -> StoreState {
        let image=UIGraphicsImageRenderer(size:CGSize(width:8,height:8)).image { context in UIColor.blue.setFill();context.fill(CGRect(x:0,y:0,width:8,height:8)) }
        let asset=try LocalImages.store(XCTUnwrap(image.jpegData(compressionQuality:0.8)))
        var state=StoreState();state.images=[asset];state.ingredients=[.init(id:"food",name:"Old food",imageID:asset.id)]
        state.recipes=[.init(id:"recipe",name:"Old recipe",imageID:asset.id)]
        state.lots=[.init(id:"stock",ingredientID:"food",remainingQuantity:100,confidence:.exact)]
        return state
    }
    private func target() -> StoreState {
        var state=StoreState();state.ingredients=[.init(id:"food",name:"Revised food")];state.recipes=[.init(id:"recipe",name:"Revised recipe")]
        state.lots=[.init(id:"stock",ingredientID:"food",remainingQuantity:42,confidence:.exact)];return state
    }
    private func removePhotos(_ states: [StoreState]) {
        for state in states { for asset in state.images { if let url=try? LocalImages.url(asset) { try? FileManager.default.removeItem(at:url) } } }
    }
    func testPhotoArchiveMappingsBytesAndIdempotencySurviveRelaunch() throws {
        let original=try source();let archive=try MappedPhotos.validate(MappedPhotos.create(state:original))
        let container=try AppStore.container(inMemory:true);let store=try AppStore(container:container)
        defer { removePhotos([original,store.state]) }
        try store.restore(target());let beforeLots=store.state.lots
        try MappedPhotos.merge(archive,store:store)
        XCTAssertEqual(store.state.ingredients[0].imageID,original.images[0].id);XCTAssertEqual(store.state.recipes[0].imageID,original.images[0].id)
        XCTAssertEqual(store.state.lots,beforeLots);XCTAssertEqual(store.state.ingredients[0].name,"Revised food")
        let merged=store.state;try MappedPhotos.merge(archive,store:store);XCTAssertEqual(store.state,merged)
        let reopened=try AppStore(container:container);XCTAssertEqual(reopened.state,merged)
        let bytes=try Data(contentsOf:LocalImages.url(XCTUnwrap(reopened.state.images.first)))
        XCTAssertEqual(bytes,archive.bytesByImageID[original.images[0].id]);XCTAssertNotNil(try LocalImages.validated(bytes))
    }
    func testFullBackupIsAcceptedAsPhotoSourceWithoutOldBalancesOrHistory() throws {
        let original=try source();let archive=try MappedPhotos.validate(PhotoBackup.create(state:original))
        let store=try AppStore(container:AppStore.container(inMemory:true));defer { removePhotos([original,store.state]) }
        try store.restore(target());try MappedPhotos.merge(archive,store:store)
        XCTAssertEqual(store.state.lots[0].remainingQuantity,42);XCTAssertTrue(store.state.transactions.isEmpty);XCTAssertTrue(store.state.consumptions.isEmpty)
        XCTAssertEqual(store.state.images.map(\.id),original.images.map(\.id))
    }
    func testCleanSnapshotCombinesPhotoSourceBeforeAtomicReplacement() throws {
        let original=try source();let archive=try MappedPhotos.validate(PhotoBackup.create(state:original))
        var clean=target();clean.images=original.images;clean.ingredients[0].imageID=original.images[0].id;clean.recipes[0].imageID=original.images[0].id
        for asset in original.images { try FileManager.default.removeItem(at:LocalImages.url(asset)) }
        let combined=try MappedPhotos.combine(replacement:clean,source:archive)
        let store=try AppStore(container:AppStore.container(inMemory:true));defer { removePhotos([original,store.state]) }
        XCTAssertTrue(store.state.ingredients.isEmpty)
        try PhotoBackup.restore(combined,store:store)
        XCTAssertEqual(store.state.lots[0].remainingQuantity,42);XCTAssertEqual(store.state.ingredients[0].name,"Revised food")
        XCTAssertEqual(store.state.images[0].id,original.images[0].id);XCTAssertNotEqual(store.state.images[0].fileName,original.images[0].fileName)
        XCTAssertTrue(FileManager.default.fileExists(atPath:try LocalImages.url(store.state.images[0]).path))
    }
    func testPhotoMergeSaveFailureRollsBackMappingsAndStagedFiles() throws {
        enum Failure:Error { case outOfSpace }
        let original=try source();let archive=try MappedPhotos.validate(MappedPhotos.create(state:original))
        let container=try AppStore.container(inMemory:true);let initial=try AppStore(container:container);try initial.restore(target())
        let failing=try AppStore(container:container,saveContext:{ _ in throw Failure.outOfSpace })
        defer { removePhotos([original,failing.state]) }
        let files=try Set(FileManager.default.contentsOfDirectory(atPath:LocalImages.directory.path));let before=failing.state
        XCTAssertThrowsError(try MappedPhotos.merge(archive,store:failing))
        XCTAssertEqual(failing.state,before);XCTAssertEqual(try AppStore(container:container).state,before)
        XCTAssertEqual(try Set(FileManager.default.contentsOfDirectory(atPath:LocalImages.directory.path)),files)
    }
    func testPhotoByteCollisionAndChangedMappingPreserveExistingData() throws {
        let original=try source();let archive=try MappedPhotos.validate(MappedPhotos.create(state:original))
        let store=try AppStore(container:AppStore.container(inMemory:true));try store.restore(original)
        defer { removePhotos([original,store.state]) }
        let before=store.state;let url=try LocalImages.url(original.images[0]);let changed=Data(repeating:0,count:original.images[0].byteCount)
        try changed.write(to:url)
        XCTAssertThrowsError(try MappedPhotos.merge(archive,store:store));XCTAssertEqual(store.state,before);XCTAssertEqual(try Data(contentsOf:url),changed)
        var other=target();other.ingredients[0].imageID="different-photo";try store.restore(other)
        XCTAssertThrowsError(try MappedPhotos.merge(archive,store:store));XCTAssertEqual(store.state,other)
    }
    func testPhotoPackageRejectsCorruptChangedUnexpectedAndUnsafeEntries() throws {
        let original=try source();defer { removePhotos([original]) }
        let archive=try MappedPhotos.create(state:original);let files=try XCTUnwrap(archive.fileWrappers);let asset=original.images[0]
        var corrupt=files;corrupt[asset.fileName]=FileWrapper(regularFileWithContents:Data(repeating:0,count:asset.byteCount));XCTAssertThrowsError(try MappedPhotos.validate(FileWrapper(directoryWithFileWrappers:corrupt)))
        var extra=files;extra["unlisted.jpg"]=FileWrapper(regularFileWithContents:Data([1]));XCTAssertThrowsError(try MappedPhotos.validate(FileWrapper(directoryWithFileWrappers:extra)))
        var missing=files;missing.removeValue(forKey:asset.fileName);XCTAssertThrowsError(try MappedPhotos.validate(FileWrapper(directoryWithFileWrappers:missing)))
        var unsafe=files;unsafe[asset.fileName]=FileWrapper(symbolicLinkWithDestinationURL:URL(fileURLWithPath:"/tmp/private.jpg"));XCTAssertThrowsError(try MappedPhotos.validate(FileWrapper(directoryWithFileWrappers:unsafe)))
        var mismatched=original;mismatched.images[0].byteCount += 1
        XCTAssertThrowsError(try MappedPhotos.combine(replacement:mismatched,source:MappedPhotos.validate(archive)))
    }
}
