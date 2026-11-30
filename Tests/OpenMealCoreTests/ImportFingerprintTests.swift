import Foundation
import XCTest
@testable import OpenMealCore

final class ImportFingerprintTests: XCTestCase {
    private func document(quantity: Decimal = 100, unknown: String = "{\"flag\":true,\"number\":1,\"text\":\"synthetic/value\",\"items\":[1,2]}") throws -> Data {
        let envelope = DocumentEnvelope(documentType: .ingredientCatalogue, documentID: "synthetic-portability", createdAt: Date(timeIntervalSince1970: 0), source: "https://synthetic.invalid/example", payload: .init(ingredients: [.init(id: "synthetic-food", name: "Synthetic", referenceQuantity: quantity)]))
        let encoded = String(decoding: try CoreJSON.encoder().encode(envelope), as: UTF8.self)
        return Data((String(encoded.dropLast()) + ",\"future\":" + unknown + "}").utf8)
    }
    private func importedWithAlternateRepresentation(_ data: Data) throws -> StoreState {
        var state = StoreState(); _ = try PlanImporter.apply(data: data, state: &state)
        let first = try XCTUnwrap(state.imports.first?.fingerprint.split(separator: ":").first)
        let raw = try JSONSerialization.jsonObject(with: data)
        let representation = try JSONSerialization.data(withJSONObject: raw, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        let alternative = String(first) + ":" + representation.base64EncodedString()
        XCTAssertNotEqual(state.imports[0].fingerprint, alternative)
        state.imports[0].fingerprint = alternative
        return state
    }
    func testLegacyRawRepresentationRemainsDuplicateWithoutRewritingState() throws {
        let data = try document(); var state = try importedWithAlternateRepresentation(data)
        let before = state
        XCTAssertTrue(try PlanImporter.preview(data: data, state: state).isDuplicate)
        XCTAssertEqual(state, before)
        XCTAssertTrue(try PlanImporter.apply(data: data, state: &state).isDuplicate)
        XCTAssertEqual(state, before)
    }
    func testUnknownBooleanCannotBecomeNumber() throws {
        let data = try document(); var state = try importedWithAlternateRepresentation(data)
        let before = state
        let changed = try document(unknown: "{\"flag\":1,\"number\":1,\"text\":\"synthetic/value\",\"items\":[1,2]}")
        XCTAssertThrowsError(try PlanImporter.apply(data: changed, state: &state)); XCTAssertEqual(state, before)
    }
    func testUnknownContentAndArrayOrderStillConflict() throws {
        let state = try importedWithAlternateRepresentation(document())
        for unknown in [
            "{\"flag\":true,\"number\":2,\"text\":\"synthetic/value\",\"items\":[1,2]}",
            "{\"flag\":true,\"number\":\"1\",\"text\":\"synthetic/value\",\"items\":[1,2]}",
            "{\"flag\":true,\"number\":1,\"text\":\"changed\",\"items\":[1,2]}",
            "{\"flag\":true,\"number\":1,\"items\":[1,2]}",
            "{\"flag\":true,\"number\":1,\"text\":\"synthetic/value\",\"items\":[2,1]}",
            "{\"flag\":true,\"number\":1,\"text\":\"synthetic/value\",\"items\":[1,2],\"added\":null}"
        ] { XCTAssertThrowsError(try PlanImporter.preview(data: document(unknown: unknown), state: state)) }
    }
    func testKnownDecimalPrecisionCannotBeHiddenByRawNumberAliasing() throws {
        let first = try XCTUnwrap(Decimal(string: "1.00000000000000000001"))
        let second = try XCTUnwrap(Decimal(string: "1.00000000000000000002"))
        let data = try document(quantity: first); let changed = try document(quantity: second)
        let state = try importedWithAlternateRepresentation(data)
        func rawDouble(_ data: Data) throws -> Double {
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            let payload = try XCTUnwrap(object["payload"] as? [String: Any])
            let ingredients = try XCTUnwrap(payload["ingredients"] as? [[String: Any]])
            return try XCTUnwrap(ingredients.first?["referenceQuantity"] as? NSNumber).doubleValue
        }
        XCTAssertEqual(try rawDouble(data), try rawDouble(changed))
        XCTAssertNotEqual(try CoreJSON.decoder().decode(DocumentEnvelope.self, from: data), try CoreJSON.decoder().decode(DocumentEnvelope.self, from: changed))
        XCTAssertThrowsError(try PlanImporter.preview(data: changed, state: state))
    }
    func testEquivalentUnknownNumericRepresentationsRemainDuplicate() throws {
        let data = try document(unknown: "{\"number\":1.0,\"fraction\":0.125,\"null\":null}")
        var state = try importedWithAlternateRepresentation(data)
        let before = state
        let equivalent = try document(unknown: "{\"number\":1e0,\"fraction\":1.25e-1,\"null\":null}")
        XCTAssertTrue(try PlanImporter.apply(data: equivalent, state: &state).isDuplicate)
        XCTAssertEqual(state, before)
    }
    func testMalformedSavedFingerprintCannotEnableFallback() throws {
        let data = try document(); let original = try importedWithAlternateRepresentation(data)
        for fingerprint in ["invalid", "invalid:invalid", original.imports[0].fingerprint + ":extra"] {
            var state = original; state.imports[0].fingerprint = fingerprint
            XCTAssertThrowsError(try PlanImporter.preview(data: data, state: state))
        }
    }
    func testUnknownUnicodeStringAndKeyChangesRemainConflicts() throws {
        let data = try document(unknown: "{\"text\":\"\u{00e9}\",\"\u{00e9}\":true}")
        let state = try importedWithAlternateRepresentation(data)
        for changed in ["{\"text\":\"e\u{0301}\",\"\u{00e9}\":true}", "{\"text\":\"\u{00e9}\",\"e\u{0301}\":true}"] {
            XCTAssertThrowsError(try PlanImporter.preview(data: document(unknown: changed), state: state))
        }
    }
}
