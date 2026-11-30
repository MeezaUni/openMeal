import Foundation
import CoreFoundation

enum ImportFingerprint {
    static func matches(saved: String, current: String, document: DocumentEnvelope, rawObject: Any) -> Bool {
        if saved == current { return true }
        let parts = saved.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let decodedData = Data(base64Encoded: String(parts[0])),
              let rawData = Data(base64Encoded: String(parts[1])),
              let savedDocument = try? CoreJSON.decoder().decode(DocumentEnvelope.self, from: decodedData),
              savedDocument == document,
              let savedObject = try? JSONSerialization.jsonObject(with: rawData) else { return false }
        // The decoded envelope protects exact Decimal fields. Compare the raw shape
        // separately to retain unknown content without depending on a platform's writer.
        return equalJSON(savedObject, rawObject)
    }

    private static func equalJSON(_ left: Any, _ right: Any) -> Bool {
        if left is NSNull { return right is NSNull }
        if let left = left as? NSNumber {
            guard let right = right as? NSNumber else { return false }
            // Foundation considers true and 1 numerically equal; JSON does not.
            let leftIsBoolean = CFGetTypeID(left) == CFBooleanGetTypeID()
            let rightIsBoolean = CFGetTypeID(right) == CFBooleanGetTypeID()
            guard leftIsBoolean == rightIsBoolean else { return false }
            return left.compare(right) == .orderedSame
        }
        if let left = left as? String {
            guard let right = right as? String else { return false }
            return left.utf8.elementsEqual(right.utf8)
        }
        if let left = left as? [String: Any] {
            guard let right = right as? [String: Any],
                  Set(left.keys.map { Array($0.utf8) }) == Set(right.keys.map { Array($0.utf8) }) else { return false }
            return left.allSatisfy { key, value in
                guard let other = right[key] else { return false }
                return equalJSON(value, other)
            }
        }
        if let left = left as? [Any] {
            guard let right = right as? [Any], left.count == right.count else { return false }
            return zip(left, right).allSatisfy { equalJSON($0.0, $0.1) }
        }
        return false
    }
}
