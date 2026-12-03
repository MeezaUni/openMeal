import Foundation

/// Explicit user-reviewed correction of a current lot. Historical purchase rows remain intact.
public struct LotQuantityCorrection: Codable, Equatable, Sendable {
    public var lotID: String
    public var originalQuantity: Decimal?
    public var remainingQuantity: Decimal
    public var unit: MeasureUnit
    public var confidence: QuantityConfidence
    public var reason: String
    public init(lotID: String, originalQuantity: Decimal?, remainingQuantity: Decimal, unit: MeasureUnit, confidence: QuantityConfidence, reason: String) {
        self.lotID=lotID; self.originalQuantity=originalQuantity; self.remainingQuantity=remainingQuantity; self.unit=unit; self.confidence=confidence; self.reason=reason
    }
}

public struct ReconciliationPreparation: Codable, Equatable, Sendable {
    public var batch: PreparedBatch
    public var operationID: String
    public init(batch: PreparedBatch, operationID: String) { self.batch=batch; self.operationID=operationID }
}

public struct ReconciliationLotTransfer: Codable, Equatable, Sendable {
    public var lotID: String
    public var storage: String
    public var frozenDate: String?
    public var notes: String?
    public init(lotID: String, storage: String, frozenDate: String? = nil, notes: String? = nil) { self.lotID=lotID; self.storage=storage; self.frozenDate=frozenDate; self.notes=notes }
}

public struct ReconciliationWaste: Codable, Equatable, Sendable {
    public var lotID: String
    public var quantity: Decimal
    public var unit: MeasureUnit
    public var reason: String
    public var operationID: String
    public init(lotID: String, quantity: Decimal, unit: MeasureUnit, reason: String, operationID: String) { self.lotID=lotID; self.quantity=quantity; self.unit=unit; self.reason=reason; self.operationID=operationID }
}

/// A guarded operation list, separate from an ordinary meal-plan import or replace restore.
/// Expected snapshots keep later purchases/consumption/local edits from being overwritten.
public struct DataReconciliationRequest: Codable, Equatable, Sendable {
    public var formatVersion: Int
    public var id: String
    public var expectedStates: [StoreState]
    public var ingredientCorrections: [IngredientDefinition]
    public var lotCorrections: [LotQuantityCorrection]
    public var planDocument: DocumentEnvelope?
    public var preparations: [ReconciliationPreparation]
    public var physicalTaskIDs: [String]
    public var lotTransfers: [ReconciliationLotTransfer]
    public var wastes: [ReconciliationWaste]
    public init(formatVersion: Int = 1, id: String, expectedStates: [StoreState], ingredientCorrections: [IngredientDefinition] = [], lotCorrections: [LotQuantityCorrection] = [], planDocument: DocumentEnvelope? = nil, preparations: [ReconciliationPreparation] = [], physicalTaskIDs: [String] = [], lotTransfers: [ReconciliationLotTransfer] = [], wastes: [ReconciliationWaste] = []) {
        self.formatVersion=formatVersion; self.id=id; self.expectedStates=expectedStates; self.ingredientCorrections=ingredientCorrections; self.lotCorrections=lotCorrections; self.planDocument=planDocument; self.preparations=preparations; self.physicalTaskIDs=physicalTaskIDs; self.lotTransfers=lotTransfers; self.wastes=wastes
    }
}

public struct ReconciliationPreview: Equatable, Sendable {
    public var id: String
    public var isDuplicate: Bool
    public var ingredientCorrections: Int
    public var lotCorrections: Int
    public var marinadeBatches: Int
    public var assignedPortions: Int
    public var completedPhysicalTasks: Int
    public var wasteOperations: Int
    public var warnings: [String]
}

public enum DataReconciliation {
    public static func preview(data: Data, state: StoreState) throws -> ReconciliationPreview { try candidate(data: data, state: state).1 }
    @discardableResult public static func apply(data: Data, state: inout StoreState) throws -> ReconciliationPreview {
        let result = try candidate(data: data, state: state); state = result.0; return result.1
    }
    private static func portablePhotoNames(_ state: StoreState) -> StoreState {
        var value = state
        value.images = value.images.map { image in var copy=image; copy.fileName=image.id + ".jpg"; return copy }
        return value
    }
    private static func candidate(data: Data, state: StoreState) throws -> (StoreState, ReconciliationPreview) {
        guard data.count <= PlanImporter.maximumDocumentBytes else { throw DomainError("Reconciliation exceeds 20 MiB limit") }
        let request = try CoreJSON.decoder().decode(DataReconciliationRequest.self, from: data)
        guard request.formatVersion == 1, !request.expectedStates.isEmpty, request.expectedStates.count <= 3 else { throw DomainError("Unsupported reconciliation format or missing expected snapshot") }
        try PlanImporter.id(request.id)
        let identity = try InventoryEngine.fingerprint("dataReconciliation", request)
        var preview = ReconciliationPreview(id: request.id, isDuplicate: false, ingredientCorrections: request.ingredientCorrections.count, lotCorrections: request.lotCorrections.count, marinadeBatches: request.preparations.count, assignedPortions: request.preparations.reduce(0) { $0 + ($1.batch.portionRecords?.count ?? 0) }, completedPhysicalTasks: request.physicalTaskIDs.count, wasteOperations: request.wastes.count, warnings: [])
        if let receipt = state.receipts.first(where: { $0.id == request.id }) {
            // Different Foundation writers can serialize equal Decimal fields differently.
            let prefix = "dataReconciliation:"
            let saved = receipt.fingerprint.hasPrefix(prefix) ? Data(receipt.fingerprint.dropFirst(prefix.count).utf8) : Data()
            guard receipt.reversedBy == nil, receipt.fingerprint == identity || (try? CoreJSON.decoder().decode(DataReconciliationRequest.self, from: saved)) == request else { throw DomainError("Reconciliation ID was reused with different content") }
            preview.isDuplicate=true; return (state, preview)
        }
        try PlanImporter.validateState(state)
        guard request.expectedStates.contains(where: { portablePhotoNames($0) == portablePhotoNames(state) }) else { throw DomainError("Current data differs from the supplied reconciliation snapshot. Export the latest database; no changes were applied.") }
        guard Set(request.ingredientCorrections.map(\.id)).count == request.ingredientCorrections.count,
              Set(request.lotCorrections.map(\.lotID)).count == request.lotCorrections.count,
              Set(request.physicalTaskIDs).count == request.physicalTaskIDs.count,
              Set(request.lotTransfers.map(\.lotID)).count == request.lotTransfers.count else { throw DomainError("Duplicate reconciliation correction or physical task") }
        let operationIDs = request.preparations.map(\.operationID) + request.wastes.map(\.operationID)
        guard !operationIDs.contains(request.id), Set(operationIDs).count == operationIDs.count else { throw DomainError("Reconciliation operation IDs must be distinct") }
        var next=state
        for corrected in request.ingredientCorrections {
            guard let index=next.ingredients.firstIndex(where: { $0.id == corrected.id }) else { throw DomainError("Ingredient corrections must reuse an existing identity") }
            var value=corrected; value.imageID=next.ingredients[index].imageID
            next.ingredients[index]=value
        }
        for (index, correction) in request.lotCorrections.enumerated() {
            try InventoryEngine.correctLotQuantityUnit(state: &next, correction: correction, operationID: request.id + ".lot." + String(index))
        }
        // Legacy row taps recorded only a Boolean. Reopen those markers before the
        // recipe/task revision so the new explicit historical task time can be saved.
        // Actual completed accounting remains protected and can never be rewritten here.
        for preparation in request.preparations {
            if let taskID=preparation.batch.preparationTaskID, let task=next.tasks.first(where: { $0.id == taskID }), task.completed {
                guard task.completionOperationID == nil else { throw DomainError("Preparation task already has recorded accounting") }
                try PreparationTasks.undo(state: &next, taskID: taskID, reversalID: preparation.operationID + ".reopenLegacy")
            }
        }
        if let document=request.planDocument {
            guard document.documentType == .mealPlan else { throw DomainError("Reconciliation plan document must be a meal plan") }
            _ = try PlanImporter.apply(data: CoreJSON.encoder().encode(document), state: &next)
        }
        for preparation in request.preparations {
            if let taskID=preparation.batch.preparationTaskID, let task=next.tasks.first(where: { $0.id == taskID }), task.completed {
                guard task.completionOperationID == nil else { throw DomainError("Preparation task already has recorded accounting") }
                try PreparationTasks.undo(state: &next, taskID: taskID, reversalID: preparation.operationID + ".reopenLegacy")
            }
            try InventoryEngine.prepare(state: &next, batch: preparation.batch, operationID: preparation.operationID, allowPendingStockReconciliation: true)
        }
        for transfer in request.lotTransfers {
            try InventoryEngine.transfer(state: &next, lotID: transfer.lotID, batchID: nil, storage: transfer.storage, operationID: request.id + ".storage." + transfer.lotID, frozenDate: transfer.frozenDate)
            if let notes=transfer.notes, let lot=next.lots.first(where: { $0.id == transfer.lotID }) {
                try InventoryEngine.updateLotDetails(state: &next, lotID: lot.id, purchaseDate: lot.purchaseDate, expiryDate: lot.expiryDate, price: lot.price, currency: lot.currency, notes: notes, operationID: request.id + ".notes." + lot.id)
            }
        }
        for taskID in request.physicalTaskIDs {
            guard let task=next.tasks.first(where: { $0.id == taskID }) else { throw DomainError("Completed physical task is missing") }
            if !task.completed { try PreparationTasks.complete(state: &next, taskID: taskID, operationID: request.id + ".task." + taskID) }
        }
        for waste in request.wastes {
            guard !waste.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("Waste reason is required") }
            let first=next.transactions.count
            try InventoryEngine.waste(state: &next, batchID: nil, lotID: waste.lotID, quantity: waste.quantity, unit: waste.unit, operationID: waste.operationID, isSpoilage: true)
            for index in first..<next.transactions.count { next.transactions[index].reason += ": " + waste.reason }
        }
        // Individual accounting operations retain their own safe undo snapshots. This
        // receipt only makes the reviewed package retry idempotent; it cannot reset data.
        next.receipts.append(.init(id: request.id, fingerprint: identity))
        next.schemaVersion=max(next.schemaVersion,2)
        try PlanImporter.validateState(next)
        let pending=request.preparations.flatMap { $0.batch.actualIngredients }.filter { $0.stockDeductionPending == true }
        if !pending.isEmpty { preview.warnings.append("Whole-food stock debit is pending reconciliation for \(pending.count) preparation ingredient entries; remaining source stock is unknown until measured.") }
        preview.warnings.append("Generic nutrition and user-followed ingredient estimates are planning estimates. Wet portion weights and cooked yields remain unmeasured.")
        return (next,preview)
    }
}

public extension InventoryEngine {
    static func correctLotQuantityUnit(state: inout StoreState, correction: LotQuantityCorrection, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("correctLotQuantityUnit", correction)) { next in
            guard let index=next.lots.firstIndex(where: { $0.id == correction.lotID }), correction.confidence != .unknown,
                  !correction.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("Select an existing lot, known confidence and correction reason") }
            try DecimalRules.nonnegative(correction.remainingQuantity, "Corrected quantity")
            if let original=correction.originalQuantity { try DecimalRules.nonnegative(original, "Corrected original quantity") }
            let old=next.lots[index]
            next.lots[index].originalQuantity=correction.originalQuantity; next.lots[index].remainingQuantity=correction.remainingQuantity
            next.lots[index].unit=correction.unit; next.lots[index].confidence=correction.confidence
            if old.unit != correction.unit {
                next.transactions.append(.init(operationID: operationID, kind: .adjustment, ingredientID: old.ingredientID, lotID: old.id, quantity: -(old.remainingQuantity ?? 0), unit: old.unit, reason: "Retire erroneous current unit; historical purchase retained. " + correction.reason))
                next.transactions.append(.init(operationID: operationID, kind: .adjustment, ingredientID: old.ingredientID, lotID: old.id, quantity: correction.remainingQuantity, unit: correction.unit, reason: "Establish corrected current quantity. " + correction.reason))
            } else {
                next.transactions.append(.init(operationID: operationID, kind: .adjustment, ingredientID: old.ingredientID, lotID: old.id, quantity: correction.remainingQuantity - (old.remainingQuantity ?? 0), unit: old.unit, reason: correction.reason))
            }
        }
    }
}
