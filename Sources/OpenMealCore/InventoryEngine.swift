import Foundation

/// All mutations stage a value copy, validate it, then publish it once.
public enum InventoryEngine {
    /// Moves prepared portions into a separately named container without using raw stock.
    public static func splitBatch(state: inout StoreState, batchID: String, containerID: String, name: String, portions: Decimal, storage: String, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("splitBatch", [batchID, containerID, name, portions.description, storage])) { next in
            try splitPrepared(&next, batchID: batchID, containerID: containerID, name: name, portions: portions, quantity: nil, storage: storage, operationID: operationID)
        }
    }
    /// `quantity` uses the parent's recorded yield unit; no mass/count conversion is inferred.
    public static func splitBatchWeight(state: inout StoreState, batchID: String, containerID: String, name: String, quantity: Decimal, storage: String, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("splitBatchWeight", [batchID, containerID, name, quantity.description, storage])) { next in
            try DecimalRules.positive(quantity, "Container quantity")
            guard let parent = next.batches.first(where: { $0.id == batchID }), let original = parent.preparedQuantity else { throw DomainError("Record the prepared yield before splitting by weight") }
            try splitPrepared(&next, batchID: batchID, containerID: containerID, name: name, portions: quantity * parent.originalPortions / original, quantity: quantity, storage: storage, operationID: operationID)
        }
    }
    private static func splitPrepared(_ state: inout StoreState, batchID: String, containerID: String, name: String, portions requestedPortions: Decimal, quantity: Decimal?, storage: String, operationID: String, recordTransfer: Bool = true) throws {
        try DecimalRules.positive(requestedPortions, "Container portions")
        guard !containerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !storage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("Container ID, name and storage are required") }
        guard !state.batches.contains(where: { $0.id == containerID }), !state.receipts.contains(where: { $0.undo?.batchesAfter.contains(where: { $0.id == containerID }) == true }) else { throw DomainError("Container ID already has prepared food history") }
        guard let index = state.batches.firstIndex(where: { $0.id == batchID }) else { throw DomainError("Unknown prepared batch") }
        let parent = state.batches[index]
        guard parent.effectiveStage != .rawMarinated || parent.portionID == nil else { throw DomainError("Named raw portions retain their meal allocation; cook a partial amount instead of splitting this label") }
        let portions = quantity != nil && quantity == parent.remainingQuantity ? parent.remainingPortions : requestedPortions
        guard parent.status == "available", portions > 0, portions <= parent.remainingPortions else { throw DomainError("Not enough prepared portions for this container") }
        let movedQuantity = quantity ?? (portions == parent.remainingPortions ? parent.remainingQuantity : parent.preparedQuantity.map { $0 * portions / parent.originalPortions })
        if let movedQuantity {
            try DecimalRules.positive(movedQuantity, "Container yield")
            guard let available = parent.remainingQuantity, movedQuantity <= available else { throw DomainError("Container quantity exceeds remaining prepared yield") }
        }
        state.batches[index].remainingPortions -= portions
        if let movedQuantity, let remaining = parent.remainingQuantity { state.batches[index].remainingQuantity = remaining - movedQuantity }
        if state.batches[index].remainingPortions == 0 { state.batches[index].status = "transferred"; if parent.remainingQuantity != nil { state.batches[index].remainingQuantity = 0 } }
        // Keep the parent's original snapshot intact. The child carries only its
        // transferred share, using measured yield directly when it was supplied.
        let numerator = quantity ?? portions, denominator = quantity == nil ? parent.originalPortions : parent.preparedQuantity!
        var child = parent
        child.id = containerID; child.name = name.trimmingCharacters(in: .whitespacesAndNewlines); child.storage = storage.trimmingCharacters(in: .whitespacesAndNewlines)
        child.originalPortions = portions; child.remainingPortions = portions; child.preparedQuantity = movedQuantity; child.remainingQuantity = movedQuantity
        child.actualIngredients = parent.actualIngredients.map { line in var result = line; if numerator != denominator { result.quantity = line.quantity * numerator / denominator; if let stock = line.stockQuantity { result.stockQuantity = stock * numerator / denominator } }; return result }
        child.nutrition = numerator == denominator ? parent.nutrition : NutritionEngine.scale(parent.nutrition, numerator: numerator, denominator: denominator)
        child.status = "available"; child.mealID = nil; child.requirementID = nil; child.portionRecords = nil; child.preparationTaskID = nil; child.parentBatchID = parent.id; child.portionID = nil; child.assignedMealID = nil
        if let grams = parent.rawProteinGrams { child.rawProteinGrams = grams * portions / parent.originalPortions }
        state.batches.append(child)
        let moved = movedQuantity ?? portions, unit = movedQuantity == nil ? MeasureUnit.count : parent.unit
        let reason = "Split prepared food from \(batchID) into \(containerID)"
        if recordTransfer { state.transactions.append(.init(operationID: operationID, kind: .transfer, batchID: batchID, quantity: -moved, unit: unit, reason: reason))
        state.transactions.append(.init(operationID: operationID, kind: .transfer, batchID: containerID, quantity: moved, unit: unit, reason: reason)) }
    }
    /// Explicitly attach already-prepared stock to a dated meal. This is an allocation link,
    /// not preparation or consumption; the batch can serve several meals.
    public static func assignBatch(state: inout StoreState, batchID: String, mealID: String, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("assignBatch", [batchID,mealID])) { next in
            guard let batch=next.batches.first(where:{$0.id==batchID}),batch.status=="available",batch.effectiveStage == .readyToEat,batch.remainingPortions>0 else { throw DomainError("No prepared portions remain in this batch.") }
            guard let index=next.meals.firstIndex(where:{$0.id==mealID}) else { throw DomainError("Scheduled meal no longer exists.") }
            let meal=next.meals[index]
            guard [.planned,.preparing,.rescheduled].contains(meal.status),meal.batchID==nil else { throw DomainError("Meal already has preparation or consumption history.") }
            guard batch.recipeSnapshot?.id==meal.recipeID else { throw DomainError("Choose prepared food made from this meal's recipe.") }
            next.meals[index].batchID=batchID; next.meals[index].status = .prepared
            next.transactions.append(.init(operationID:operationID,kind:.transfer,batchID:batchID,quantity:0,unit:.count,reason:"Prepared food assigned to scheduled meal",mealID:mealID))
        }
    }
    public static func wastePortions(state: inout StoreState, batchID: String, portions: Decimal, operationID: String, isSpoilage: Bool = false) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint(isSpoilage ? "spoilPortions" : "wastePortions", [batchID, portions.description])) { next in
            let first = next.transactions.count
            try useBatch(&next, batchID: batchID, portions: portions, quantity: nil, mealID: nil, operationID: operationID, waste: true)
            if isSpoilage { classifySpoilage(&next, since: first) }
        }
    }
    public static func transfer(state: inout StoreState, lotID: String?, batchID: String?, storage: String, operationID: String, frozenDate: String? = nil, defrostedDate: String? = nil) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("transfer", [lotID ?? "", batchID ?? "", storage, frozenDate ?? "", defrostedDate ?? ""])) { next in
            guard (lotID == nil) != (batchID == nil), !storage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("Select one stock record and a storage location") }
            if let frozenDate { try DateRules.validateDate(frozenDate) }
            if let defrostedDate { try DateRules.validateDate(defrostedDate) }
            if let lotID {
                guard defrostedDate == nil else { throw DomainError("Defrosted dates belong to prepared batches.") }
                guard let index = next.lots.firstIndex(where: { $0.id == lotID }) else { throw DomainError("Unknown lot") }
                let before = next.lots[index].storage; next.lots[index].storage = storage
                if let frozenDate { next.lots[index].frozenDate = frozenDate }
                next.transactions.append(.init(operationID: operationID, kind: .transfer, ingredientID: next.lots[index].ingredientID, lotID: lotID, quantity: 0, unit: next.lots[index].unit, reason: "Transfer from \(before) to \(storage)"))
            } else if let batchID {
                guard let index = next.batches.firstIndex(where: { $0.id == batchID }) else { throw DomainError("Unknown batch") }
                let before = next.batches[index].storage; next.batches[index].storage = storage
                if let frozenDate { next.batches[index].frozenDate = frozenDate }
                if let defrostedDate { next.batches[index].defrostedDate = defrostedDate }
                next.transactions.append(.init(operationID: operationID, kind: .transfer, batchID: batchID, quantity: 0, unit: next.batches[index].unit, reason: "Transfer from \(before) to \(storage)"))
            }
        }
    }
    /// Logs user-entered outside food without creating or consuming pantry stock.
    public static func logExternal(state: inout StoreState, log: ConsumptionLog, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("external", log)) { next in
            guard log.operationID == operationID, log.external, log.batchID == nil, !log.reversed, !next.consumptions.contains(where: { $0.id == log.id }) else { throw DomainError("Invalid external food log") }
            next.consumptions.append(log)
            next.transactions.append(.init(operationID: operationID, kind: .consumption, quantity: -(log.quantity ?? log.portions), unit: log.unit ?? .count, reason: "External food: \(log.name)", mealID: log.mealID))
        }
    }
    public static func markUnknown(state: inout StoreState, lotID: String, reason: String, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("unknown", [lotID, reason])) { next in
            guard let index = next.lots.firstIndex(where: { $0.id == lotID }), !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("Select a lot and enter a reason") }
            next.lots[index].remainingQuantity = nil; next.lots[index].confidence = .unknown
            next.transactions.append(.init(operationID: operationID, kind: .adjustment, ingredientID: next.lots[index].ingredientID, lotID: lotID, quantity: 0, unit: next.lots[index].unit, reason: "Quantity marked unknown: " + reason))
        }
    }
    /// Existing pantry stock is a balance adjustment, never a fabricated purchase.
    public static func addOpeningBalance(state: inout StoreState, lot: InventoryLot, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("openingBalance", lot)) { next in
            guard !next.lots.contains(where: { $0.id == lot.id }) else { throw DomainError("Lot ID already exists") }
            guard next.ingredients.contains(where: { $0.id == lot.ingredientID }) else { throw DomainError("Unknown ingredient") }
            if let date = lot.purchaseDate { try DateRules.validateDate(date) }
            if let date = lot.expiryDate { try DateRules.validateDate(date) }
            guard lot.currency.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil else { throw DomainError("Currency must be a three-letter code such as INR or AED") }
            next.lots.append(lot)
            next.transactions.append(.init(operationID: operationID, kind: .adjustment, ingredientID: lot.ingredientID, lotID: lot.id, quantity: lot.remainingQuantity ?? 0, unit: lot.unit, reason: lot.remainingQuantity == nil ? "Opening pantry balance; quantity unknown" : "Opening pantry balance"))
        }
    }
    public static func purchase(state: inout StoreState, lot: InventoryLot, operationID: String) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("purchase", lot)) { next in
            guard !next.lots.contains(where: { $0.id == lot.id }) else { throw DomainError("Lot ID already exists") }
            guard next.ingredients.contains(where: { $0.id == lot.ingredientID }) else { throw DomainError("Unknown ingredient") }
            guard lot.originalQuantity == lot.remainingQuantity else { throw DomainError("New purchase must have its full original quantity") }
            next.lots.append(lot)
            next.transactions.append(.init(operationID: operationID, kind: .purchase, ingredientID: lot.ingredientID, lotID: lot.id, quantity: lot.remainingQuantity ?? 0, unit: lot.unit, reason: lot.remainingQuantity == nil ? "Purchased; quantity unknown" : "Purchase"))
        }
    }

    public static func prepare(state: inout StoreState, batch: PreparedBatch, operationID: String, allowPendingStockReconciliation: Bool = false) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("prepare", batch)) { next in
            let firstTransaction = next.transactions.count
            guard !next.batches.contains(where: { $0.id == batch.id }) else { throw DomainError("Batch ID already exists") }
            if let requirementID=batch.requirementID {
                guard let requirement=next.batchRequirements.first(where:{$0.id==requirementID}),requirement.recipeID==batch.recipeSnapshot?.id else { throw DomainError("Batch requirement is missing or uses another recipe.") }
                if let planned = requirement.portions { guard batch.originalPortions == requirement.servings, batch.portionRecords?.count == planned.count else { throw DomainError("Confirm each planned portion and the matching batch serving count") } }
                guard !next.batches.contains(where:{$0.requirementID==requirementID}) else { throw DomainError("This batch requirement has already been prepared.") }
            }
            try DecimalRules.positive(batch.originalPortions, "Batch portions")
            guard batch.remainingPortions == batch.originalPortions, batch.remainingQuantity == batch.preparedQuantity else { throw DomainError("New batch must have its full original yield") }
            guard !batch.actualIngredients.isEmpty || !(batch.batchInputs ?? []).isEmpty else { throw DomainError("Enter actual ingredients before preparing") }
            if let mealID = batch.mealID {
                guard let index = next.meals.firstIndex(where: { $0.id == mealID }), [.planned, .preparing, .rescheduled, .prepared, .partiallyConsumed].contains(next.meals[index].status) else { throw DomainError("Meal is missing or cannot receive this preparation") }
                if next.meals[index].batchID != nil {
                    guard batch.recipeSnapshot?.id == next.meals[index].recipeID, batch.originalPortions <= BatchPlanning.unpreparedServings(for: mealID, state: next) else { throw DomainError("The planned meal already has these prepared portions") }
                } else { next.meals[index].batchID = batch.id; next.meals[index].status = .prepared }
            }
            for line in batch.actualIngredients {
                try DecimalRules.positive(line.quantity, "Actual ingredient quantity")
                guard let ingredient = next.ingredients.first(where: { $0.id == line.ingredientID }) else { throw DomainError("Unknown ingredient") }
                if line.stockDeductionPending == true {
                    guard allowPendingStockReconciliation, batch.preparedAt <= .now else { throw DomainError("Unknown historical stock debit requires an explicit reviewed reconciliation, never ordinary cooking") }
                    guard line.requiresStockMeasurement == true, line.stockQuantity == nil,
                          let reason = line.stockDeductionReason, !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                          let lotID = line.lotID, let index = next.lots.firstIndex(where: { $0.id == lotID && $0.ingredientID == line.ingredientID }),
                          InventoryStock.isAvailable(next.lots[index]) else { throw DomainError("Pending whole-stock debit requires a selected usable lot, a reason and no guessed stock quantity") }
                    // The edible amount is known/estimated; the original whole-food debit is not.
                    // Hide the remaining whole stock until measured instead of subtracting juice grams.
                    next.lots[index].remainingQuantity = nil; next.lots[index].confidence = .unknown
                    next.transactions.append(.init(operationID: operationID, timestamp: batch.preparedAt, kind: .adjustment, ingredientID: line.ingredientID, lotID: lotID, batchID: batch.id, quantity: 0, unit: next.lots[index].unit, reason: "Pending stock reconciliation: " + reason, mealID: batch.mealID))
                    continue
                }
                if line.requiresStockMeasurement == true && line.stockQuantity == nil { throw DomainError("Weigh the whole ingredient used separately from the edible yield before preparing") }
                var required = line.stockQuantity ?? line.quantity
                try DecimalRules.positive(required, "Actual stock used")
                let candidates = next.lots.indices.filter { index in
                    let lot = next.lots[index]
                    return lot.ingredientID == line.ingredientID && (line.lotID == nil || line.lotID == lot.id) && InventoryStock.isAvailable(lot)
                }.sorted { a, b in
                    let lhs = next.lots[a], rhs = next.lots[b]
                    return (lhs.expiryDate ?? "9999-99-99", lhs.purchaseDate ?? "9999-99-99", lhs.id) < (rhs.expiryDate ?? "9999-99-99", rhs.purchaseDate ?? "9999-99-99", rhs.id)
                }
                for index in candidates where required > 0 {
                    guard let available = next.lots[index].remainingQuantity else { continue }
                    guard !next.lots[index].storage.localizedCaseInsensitiveContains("unconfirmed") else { throw DomainError("Confirm the actual storage location in lot details before preparing this food") }
                    let availableInLine: Decimal
                    do {
                        guard let quantity = try InventoryStock.knownQuantity(of: next.lots[index], ingredient: ingredient, unit: line.unit) else { continue }
                        availableInLine = quantity
                    }
                    catch { if line.lotID != nil { throw error }; continue }
                    let usedInLine = min(required, availableInLine)
                    let used = usedInLine == availableInLine ? available : try UnitConverter.convert(usedInLine, from: line.unit, to: next.lots[index].unit, ingredient: ingredient)
                    guard used <= available else { throw DomainError("Conversion would overdraw lot") }
                    next.lots[index].remainingQuantity = available - used
                    if line.quantityConfidence == .estimated { next.lots[index].confidence = .estimated }
                    let lot = next.lots[index]
                    next.transactions.append(.init(operationID: operationID, kind: .preparation, ingredientID: line.ingredientID, lotID: lot.id, batchID: batch.id, quantity: -used, unit: lot.unit, reason: "Actual ingredients used", mealID: batch.mealID))
                    required -= usedInLine
                }
                guard required == 0 else { throw DomainError("Insufficient known stock for \(ingredient.name); reconcile unknown quantities or record a purchase") }
            }
            var prepared = batch
            var contributions: [NutritionEstimate] = []
            if !batch.actualIngredients.isEmpty { contributions.append(try NutritionEngine.estimate(batch.actualIngredients, ingredients: next.ingredients)) }
            if !(batch.batchInputs ?? []).isEmpty {
                guard batch.effectiveStage == .readyToEat, let recipe = batch.recipeSnapshot else { throw DomainError("Only cooking a recipe can use raw marinated portions") }
                try unique((batch.batchInputs ?? []).map(\.batchID))
                for input in batch.batchInputs ?? [] {
                    guard let source = next.batches.first(where: { $0.id == input.batchID }), source.effectiveStage == .rawMarinated,
                          let sourceRecipe = source.recipeSnapshot?.id, (recipe.batchInputs ?? []).contains(where: { $0.recipeID == sourceRecipe }) else { throw DomainError("Choose raw marinated portions from this recipe's required batch") }
                    try DecimalRules.positive(input.portions, "Raw batch portions")
                    guard source.status == "available", input.portions <= source.remainingPortions else { throw DomainError("Not enough raw marinated portions") }
                    if let assigned = source.assignedMealID, let meal = batch.mealID, assigned != meal { throw DomainError("This portion is allocated to a different meal") }
                    let requirementIDs = (recipe.batchInputs ?? []).filter { $0.recipeID == sourceRecipe }.compactMap(\.requirementID)
                    let requirement = BatchPlanning.requirementID(of: source, in: next)
                    guard requirementIDs.isEmpty || requirement.map(requirementIDs.contains) == true else { throw DomainError("Raw portion belongs to another planned batch") }
                    let index = next.batches.firstIndex { $0.id == source.id }!
                    next.batches[index].remainingPortions -= input.portions
                    if let weight = source.preparedQuantity, let remaining = source.remainingQuantity {
                        next.batches[index].remainingQuantity = remaining - (input.portions == source.remainingPortions ? remaining : weight * input.portions / source.originalPortions)
                    }
                    if next.batches[index].remainingPortions == 0 { next.batches[index].status = "cooked"; if source.remainingQuantity != nil { next.batches[index].remainingQuantity = 0 } }
                    contributions.append(NutritionEngine.scale(source.nutrition, numerator: input.portions, denominator: source.originalPortions))
                    next.transactions.append(.init(operationID: operationID, kind: .preparation, batchID: source.id, quantity: -input.portions, unit: .count, reason: "Raw marinated portions transformed into " + batch.id, mealID: batch.mealID))
                }
                for required in recipe.batchInputs ?? [] {
                    guard (batch.batchInputs ?? []).contains(where: { use in next.batches.first { $0.id == use.batchID }?.recipeSnapshot?.id == required.recipeID }) else { throw DomainError("A required marinated batch input is missing") }
                }
            } else if !(batch.recipeSnapshot?.batchInputs ?? []).isEmpty { throw DomainError("Choose the recipe's marinated batch portions before cooking") }
            guard batch.recipeSnapshot?.stage != .rawMarinated || batch.effectiveStage == .rawMarinated else { throw DomainError("Marinade must be saved as raw marinated stock") }
            prepared.nutrition = NutritionEngine.combine(contributions)
            next.batches.append(prepared)
            if let records = batch.portionRecords {
                guard batch.effectiveStage == .rawMarinated, let requirement = next.batchRequirements.first(where: { $0.id == batch.requirementID }), let plans = requirement.portions,
                      Decimal(records.count) == batch.originalPortions, Set(records.map(\.id)) == Set(plans.map(\.id)), records.count == Set(records.map(\.id)).count else { throw DomainError("Record each planned marinade portion exactly once") }
                if let totalWeight = batch.preparedQuantity {
                    let measured = records.compactMap(\.measuredWeightGrams).reduce(Decimal.zero,+)
                    guard measured <= totalWeight, records.allSatisfy({ $0.measuredWeightGrams != nil }) ? measured == totalWeight : true else { throw DomainError("Measured portion weights must agree with the measured batch total") }
                }
                for record in records {
                    let planned = plans.first { $0.id == record.id }!
                    let childID = batch.id + "." + record.id
                    try splitPrepared(&next, batchID: batch.id, containerID: childID, name: batch.name + " · " + record.id, portions: 1, quantity: nil, storage: record.storage, operationID: operationID, recordTransfer: false)
                    let index = next.batches.firstIndex { $0.id == childID }!
                    next.transactions.append(.init(operationID: operationID, kind: .transfer, batchID: childID, quantity: 0, unit: .count, reason: "Labelled raw portion from " + batch.id))
                    next.batches[index].portionID = record.id; next.batches[index].assignedMealID = planned.mealID
                    next.batches[index].rawProteinGrams = nil
                    if let proteinID = batch.recipeSnapshot?.rawProteinIngredientID, let ingredient = next.ingredients.first(where: { $0.id == proteinID }) {
                        let actualProtein = try batch.actualIngredients.filter { $0.ingredientID == proteinID }.reduce(Decimal.zero) { sum, line in sum + (try UnitConverter.convert(line.quantity, from: line.unit, to: .g, ingredient: ingredient)) }
                        next.batches[index].rawProteinGrams = actualProtein / batch.originalPortions
                    }
                    next.batches[index].preparedQuantity = nil; next.batches[index].remainingQuantity = nil
                    if let weight = record.measuredWeightGrams { try DecimalRules.positive(weight, "Measured portion weight"); next.batches[index].preparedQuantity = weight; next.batches[index].remainingQuantity = weight }
                    if record.storage.localizedCaseInsensitiveContains("freez") { next.batches[index].frozenDate = PreparationTasks.localDate(batch.preparedAt, zone: next.settings.timeZone) }
                }
            }
            if let taskID = batch.preparationTaskID {
                guard let index = next.tasks.firstIndex(where: { $0.id == taskID }), !next.tasks[index].completed else { throw DomainError("Task is missing or already completed; undo accidental completion first") }
                let task = next.tasks[index]
                guard task.batchRequirementID == nil || task.batchRequirementID == batch.requirementID,
                      task.mealID == nil || task.mealID == batch.mealID,
                      task.recipeID == nil || task.recipeID == batch.recipeSnapshot?.id else { throw DomainError("Task does not match this preparation") }
                next.tasks[index].completed = true; next.tasks[index].completionOperationID = operationID
            }
            for index in firstTransaction..<next.transactions.count { next.transactions[index].timestamp = batch.preparedAt }
            if batch.stage != nil || batch.batchInputs != nil || batch.preparationTaskID != nil { next.schemaVersion = max(next.schemaVersion, 2) }
        }
    }

    public static func consume(state: inout StoreState, batchID: String, portions: Decimal, mealID: String?, operationID: String, consumedDate: String? = nil, consumedTimeZone: String? = nil) throws {
        try ConsumptionLog.validateConsumedDate(consumedDate, timeZone: consumedTimeZone)
        let input = [batchID, portions.description, mealID ?? ""] + (consumedDate.map { [$0, consumedTimeZone!] } ?? [])
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("consume", input)) { next in
            try useBatch(&next, batchID: batchID, portions: portions, quantity: nil, mealID: mealID, operationID: operationID, waste: false, consumedDate: consumedDate, consumedTimeZone: consumedTimeZone)
        }
    }

    /// Corrects only date metadata. Edit again to correct a mistake; the original intake remains reversible.
    public static func correctConsumptionDate(state: inout StoreState, consumptionID: String, date: String, timeZone: String, operationID: String) throws {
        try ConsumptionLog.validateConsumedDate(date, timeZone: timeZone)
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("consumptionDate", [consumptionID, date, timeZone]), recordUndo: false) { next in
            guard let index = next.consumptions.firstIndex(where: { $0.id == consumptionID }), !next.consumptions[index].reversed else { throw DomainError("Select an active consumption record") }
            let before = next.consumptions[index]
            next.consumptions[index].consumedDate = date
            next.consumptions[index].consumedTimeZone = timeZone
            // Keep the audit independent of stock references so it cannot prevent later stock undo.
            let previous = before.consumedDate.map { "\($0) [\(before.consumedTimeZone!)]" } ?? "recorded timestamp \(before.timestamp)"
            next.transactions.append(.init(operationID: operationID, kind: .adjustment, quantity: 0, unit: .count, reason: "Consumption \(consumptionID) date eaten corrected from \(previous) to \(date) [\(timeZone)]"))
        }
    }

    /// `quantity` is expressed in the batch's explicit prepared yield unit.
    public static func consumeWeight(state: inout StoreState, batchID: String, quantity: Decimal, operationID: String, mealID: String? = nil, consumedDate: String? = nil, consumedTimeZone: String? = nil) throws {
        try ConsumptionLog.validateConsumedDate(consumedDate, timeZone: consumedTimeZone)
        let input = [batchID, quantity.description, mealID ?? ""] + (consumedDate.map { [$0, consumedTimeZone!] } ?? [])
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("consumeWeight", input)) { next in
            try DecimalRules.positive(quantity, "Consumed quantity")
            guard let batch = next.batches.first(where: { $0.id == batchID }), let original = batch.preparedQuantity else { throw DomainError("Weigh and record the prepared batch yield first") }
            try useBatch(&next, batchID: batchID, portions: quantity * batch.originalPortions / original, quantity: quantity, mealID: mealID, operationID: operationID, waste: false, consumedDate: consumedDate, consumedTimeZone: consumedTimeZone)
        }
    }

    public static func waste(state: inout StoreState, batchID: String?, lotID: String?, quantity: Decimal, unit: MeasureUnit, operationID: String, isSpoilage: Bool = false) throws {
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint(isSpoilage ? "spoil" : "waste", [batchID ?? "", lotID ?? "", quantity.description, unit.rawValue])) { next in
            let first = next.transactions.count
            try DecimalRules.positive(quantity, "Waste quantity")
            guard (batchID == nil) != (lotID == nil) else { throw DomainError("Select exactly one lot or batch") }
            if let lotID {
                guard let index = next.lots.firstIndex(where: { $0.id == lotID }), let available = next.lots[index].remainingQuantity, next.lots[index].confidence != .unknown else { throw DomainError("Lot quantity is unknown; reconcile it first") }
                let ingredient = next.ingredients.first { $0.id == next.lots[index].ingredientID }
                let used = try UnitConverter.convert(quantity, from: unit, to: next.lots[index].unit, ingredient: ingredient)
                guard used <= available else { throw DomainError("Waste exceeds lot quantity") }
                next.lots[index].remainingQuantity = available - used
                next.transactions.append(.init(operationID: operationID, kind: .waste, ingredientID: next.lots[index].ingredientID, lotID: lotID, quantity: -used, unit: next.lots[index].unit, reason: "Raw ingredient waste"))
            } else if let batchID {
                guard let batch = next.batches.first(where: { $0.id == batchID }) else { throw DomainError("Unknown batch") }
                if let original = batch.preparedQuantity {
                    let used = try UnitConverter.convert(quantity, from: unit, to: batch.unit, ingredient: nil)
                    try useBatch(&next, batchID: batchID, portions: used * batch.originalPortions / original, quantity: used, mealID: nil, operationID: operationID, waste: true)
                } else {
                    guard unit == .count else { throw DomainError("Batch yield is unknown; enter waste in portions (count)") }
                    try useBatch(&next, batchID: batchID, portions: quantity, quantity: nil, mealID: nil, operationID: operationID, waste: true)
                }
            }
            if isSpoilage { classifySpoilage(&next, since: first) }
        }
    }

    private static func classifySpoilage(_ state: inout StoreState, since first: Int) {
        for index in first..<state.transactions.count {
            state.transactions[index].kind = .spoilage
            state.transactions[index].reason = state.transactions[index].lotID == nil ? "Prepared food spoilage" : "Raw ingredient spoilage"
        }
    }

    public static func updateLotDetails(state: inout StoreState, lotID: String, purchaseDate: String?, expiryDate: String?, price: Decimal?, currency: String, notes: String?, operationID: String) throws {
        let input: [String?] = [lotID,purchaseDate,expiryDate,price.map { $0.description },currency,notes]
        try mutate(&state, operationID: operationID, fingerprint: try fingerprint("lotDetails", input)) { next in
            guard let index = next.lots.firstIndex(where: { $0.id == lotID }) else { throw DomainError("Inventory lot no longer exists") }
            if let purchaseDate { try DateRules.validateDate(purchaseDate) }
            if let expiryDate { try DateRules.validateDate(expiryDate) }
            if let price { try DecimalRules.nonnegative(price, "Purchase price") }
            guard currency.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil else { throw DomainError("Currency must be a three-letter code such as INR or AED") }
            next.lots[index].purchaseDate = purchaseDate; next.lots[index].expiryDate = expiryDate
            next.lots[index].price = price; next.lots[index].currency = currency; next.lots[index].notes = notes
            let lot = next.lots[index]
            next.transactions.append(.init(operationID: operationID, kind: .adjustment, ingredientID: lot.ingredientID, lotID: lotID, quantity: 0, unit: lot.unit, reason: "Lot dates, price or notes corrected"))
        }
    }

    public static func reconcile(state: inout StoreState, lotID: String, actualQuantity: Decimal, confidence: QuantityConfidence = .exact, reason: String, operationID: String) throws {
        // Preserve legacy exact-operation fingerprints so already committed retries remain valid.
        let identity = confidence == .exact ? try fingerprint("reconcile", [lotID, actualQuantity.description, reason]) : try fingerprint("reconcileEstimated", [lotID, actualQuantity.description, confidence.rawValue, reason])
        try mutate(&state, operationID: operationID, fingerprint: identity) { next in
            guard confidence != .unknown else { throw DomainError("Known reconciliation requires exact or estimated confidence") }
            try DecimalRules.nonnegative(actualQuantity, "Actual quantity")
            guard !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("A reconciliation reason is required") }
            guard let index = next.lots.firstIndex(where: { $0.id == lotID }) else { throw DomainError("Unknown lot") }
            let before = next.lots[index].remainingQuantity
            next.lots[index].remainingQuantity = actualQuantity; next.lots[index].confidence = confidence
            next.transactions.append(.init(operationID: operationID, kind: .adjustment, ingredientID: next.lots[index].ingredientID, lotID: lotID, quantity: actualQuantity - (before ?? 0), unit: next.lots[index].unit, reason: (before == nil ? "Unknown quantity reconciled. " : "") + reason))
        }
    }

    public static func reverse(state: inout StoreState, operationID: String, reversalID: String) throws {
        let identity = try fingerprint("reverse", operationID)
        if let receipt = state.receipts.first(where: { $0.id == reversalID }) {
            guard receipt.fingerprint == identity else { throw DomainError("Operation ID was reused with changed input") }; return
        }
        try validate(state)
        guard let receiptIndex = state.receipts.firstIndex(where: { $0.id == operationID }), let undo = state.receipts[receiptIndex].undo else { throw DomainError("Operation has no reversible snapshot") }
        guard state.receipts[receiptIndex].reversedBy == nil else { throw DomainError("Operation is already reversed") }
        let affectedTasks = Set(((undo.tasksBefore ?? []) + (undo.tasksAfter ?? [])).map(\.id))
        let affectedLots = Set((undo.lotsBefore + undo.lotsAfter).map(\.id)), affectedBatches = Set((undo.batchesBefore + undo.batchesAfter).map(\.id)), affectedMeals = Set((undo.mealsBefore + undo.mealsAfter).map(\.id))
        for later in state.receipts.dropFirst(receiptIndex + 1) where later.reversedBy == nil {
            guard let other = later.undo else { continue }
            if !affectedTasks.isDisjoint(with: ((other.tasksBefore ?? []) + (other.tasksAfter ?? [])).map(\.id)) || !affectedLots.isDisjoint(with: (other.lotsBefore + other.lotsAfter).map(\.id)) || !affectedBatches.isDisjoint(with: (other.batchesBefore + other.batchesAfter).map(\.id)) || !affectedMeals.isDisjoint(with: (other.mealsBefore + other.mealsAfter).map(\.id)) { throw DomainError("Reverse dependent operations first") }
        }
        try requireUnchanged(state.tasks, after: undo.tasksAfter ?? [])
        try requireUnchanged(state.lots, after: undo.lotsAfter)
        try requireUnchanged(state.batches, after: undo.batchesAfter)
        try requireUnchanged(state.meals, after: undo.mealsAfter)
        guard !reversalID.isEmpty, reversalID != operationID else { throw DomainError("A distinct reversal ID is required") }
        var next = state
        restore(&next.tasks, before: undo.tasksBefore ?? [], after: undo.tasksAfter ?? [])
        restore(&next.lots, before: undo.lotsBefore, after: undo.lotsAfter)
        restore(&next.batches, before: undo.batchesBefore, after: undo.batchesAfter)
        restore(&next.meals, before: undo.mealsBefore, after: undo.mealsAfter)
        for index in next.consumptions.indices where undo.consumptionIDs.contains(next.consumptions[index].id) { next.consumptions[index].reversed = true }
        let rows = state.transactions.filter { $0.operationID == operationID }
        for row in rows {
            next.transactions.append(.init(operationID: reversalID, kind: .reversal, ingredientID: row.ingredientID, lotID: row.lotID, batchID: row.batchID, quantity: -row.quantity, unit: row.unit, reason: "Reverse: " + row.reason, mealID: row.mealID, reversesOperationID: operationID))
        }
        next.receipts[receiptIndex].reversedBy = reversalID
        next.receipts.append(.init(id: reversalID, fingerprint: identity))
        next.schemaVersion = max(next.schemaVersion, PlanImporter.minimumReaderVersion(for: next))
        try validate(next); state = next
    }

    private static func useBatch(_ state: inout StoreState, batchID: String, portions requestedPortions: Decimal, quantity: Decimal?, mealID: String?, operationID: String, waste: Bool, consumedDate: String? = nil, consumedTimeZone: String? = nil) throws {
        try DecimalRules.positive(requestedPortions, "Portions")
        guard let index = state.batches.firstIndex(where: { $0.id == batchID }) else { throw DomainError("Unknown prepared batch") }
        let before = state.batches[index]
        guard waste || before.effectiveStage == .readyToEat else { throw DomainError("Raw marinated food must be cooked before consumption") }
        let portions = quantity != nil && quantity == before.remainingQuantity ? before.remainingPortions : requestedPortions
        guard portions <= before.remainingPortions, before.status == "available" else { throw DomainError("Not enough prepared portions") }
        let actualQuantity = quantity ?? (portions == before.remainingPortions ? before.remainingQuantity : before.preparedQuantity.map { $0 * portions / before.originalPortions })
        if let actualQuantity, let available = before.remainingQuantity { guard actualQuantity <= available else { throw DomainError("Not enough prepared quantity") } }
        state.batches[index].remainingPortions -= portions
        if let actualQuantity, let available = before.remainingQuantity { state.batches[index].remainingQuantity = available - actualQuantity }
        if state.batches[index].remainingPortions == 0 { state.batches[index].status = waste ? "wasted" : "consumed"; if before.remainingQuantity != nil { state.batches[index].remainingQuantity = 0 } }
        state.transactions.append(.init(operationID: operationID, kind: waste ? .waste : .consumption, batchID: batchID, quantity: -(actualQuantity ?? portions), unit: actualQuantity == nil ? .count : before.unit, reason: waste ? "Prepared food waste" : "Prepared food consumed", mealID: mealID))
        if !waste {
            // Weighed intake scales directly by its yield, avoiding a repeating
            // portion ratio as an intermediate nutrition calculation.
            let numerator = quantity ?? portions, denominator = quantity == nil ? before.originalPortions : before.preparedQuantity!
            let scaled = before.actualIngredients.map { line in var result = line; if numerator != denominator { result.quantity = line.quantity * numerator / denominator; if let stock = line.stockQuantity { result.stockQuantity = stock * numerator / denominator } }; return result }
            let nutrition = numerator == denominator ? before.nutrition : NutritionEngine.scale(before.nutrition, numerator: numerator, denominator: denominator)
            state.consumptions.append(.init(operationID: operationID, name: before.name, mealID: mealID, batchID: batchID, portions: portions, quantity: actualQuantity, unit: actualQuantity == nil ? nil : before.unit, nutrition: nutrition, ingredientsSnapshot: scaled, consumedDate: consumedDate, consumedTimeZone: consumedTimeZone))
            if let mealID {
                guard let mealIndex = state.meals.firstIndex(where: { $0.id == mealID }) else { throw DomainError("Scheduled meal no longer exists") }
                let meal = state.meals[mealIndex]
                // The primary preparation link preserves history. Later intake may
                // come from another container of the same recipe; each log keeps
                // its own batch and nutrition snapshot and counts actual portions.
                guard meal.batchID != nil, meal.status != .skipped,
                      meal.batchID == batchID || before.recipeSnapshot?.id == meal.recipeID else { throw DomainError("Choose prepared food from this meal's recipe") }
                let consumed = state.consumptions.filter { $0.mealID == mealID && !$0.reversed }.reduce(Decimal.zero) { $0 + $1.portions }
                state.meals[mealIndex].status = consumed >= state.meals[mealIndex].servings ? .consumed : .partiallyConsumed
            }
        }
    }

    internal static func fingerprint<T: Encodable>(_ kind: String, _ input: T) throws -> String {
        kind + ":" + String(decoding: try CoreJSON.encoder().encode(input), as: UTF8.self)
    }
    internal static func mutate(_ state: inout StoreState, operationID: String, fingerprint: String, recordUndo: Bool = true, body: (inout StoreState) throws -> Void) throws {
        guard !operationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("An operation ID is required") }
        if let receipt = state.receipts.first(where: { $0.id == operationID }) {
            guard receipt.fingerprint == fingerprint else { throw DomainError("Operation ID was reused with changed input") }; return
        }
        try validate(state)
        var next = state; try body(&next)
        var lots = differences(state.lots, next.lots)
        let batches = differences(state.batches, next.batches), meals = differences(state.meals, next.meals)
        // A second historical pending debit can touch an already-unknown lot without
        // changing its value. Keep that dependency in undo snapshots nonetheless.
        let touchedLots = Set(next.transactions.dropFirst(state.transactions.count).compactMap(\.lotID))
        for lot in state.lots where touchedLots.contains(lot.id) && !lots.0.contains(where: { $0.id == lot.id }) { lots.0.append(lot) }
        for lot in next.lots where touchedLots.contains(lot.id) && !lots.1.contains(where: { $0.id == lot.id }) { lots.1.append(lot) }
        let tasks = differences(state.tasks, next.tasks)
        let ids = Set(state.consumptions.map(\.id))
        next.receipts.append(.init(id: operationID, fingerprint: fingerprint, undo: recordUndo ? .init(lotsBefore: lots.0, lotsAfter: lots.1, batchesBefore: batches.0, batchesAfter: batches.1, mealsBefore: meals.0, mealsAfter: meals.1, consumptionIDs: next.consumptions.filter { !ids.contains($0.id) }.map(\.id), tasksBefore: tasks.0.isEmpty && tasks.1.isEmpty ? nil : tasks.0, tasksAfter: tasks.0.isEmpty && tasks.1.isEmpty ? nil : tasks.1) : nil))
        next.schemaVersion = max(next.schemaVersion, PlanImporter.minimumReaderVersion(for: next))
        try validate(next); state = next
    }
    private static func differences<T: Identifiable & Equatable>(_ before: [T], _ after: [T]) -> ([T], [T]) where T.ID == String {
        (before.filter { value in !after.contains(value) }, after.filter { value in !before.contains(value) })
    }
    private static func requireUnchanged<T: Identifiable & Equatable>(_ current: [T], after: [T]) throws where T.ID == String {
        for value in after { guard current.first(where: { $0.id == value.id }) == value else { throw DomainError("Affected record changed; reverse dependent operations first") } }
    }
    private static func restore<T: Identifiable>(_ current: inout [T], before: [T], after: [T]) where T.ID == String {
        let affected = Set((before + after).map(\.id))
        current.removeAll { affected.contains($0.id) }; current.append(contentsOf: before)
    }

    public static func validate(_ state: StoreState) throws {
        try unique(state.ingredients.map(\.id)); try unique(state.lots.map(\.id)); try unique(state.batches.map(\.id)); try unique(state.transactions.map(\.id)); try unique(state.consumptions.map(\.id)); try unique(state.receipts.map(\.id)); try unique(state.batches.compactMap(\.requirementID))
        let ingredients = Set(state.ingredients.map(\.id)), lots = Set(state.lots.map(\.id)), batches = Set(state.batches.map(\.id)), meals = Set(state.meals.map(\.id)), receipts = Set(state.receipts.map(\.id))
        for ingredient in state.ingredients {
            try DecimalRules.positive(ingredient.referenceQuantity, "Reference quantity"); try DecimalRules.nutrition(ingredient.nutrition)
            if let value = ingredient.servingWeightGrams { try DecimalRules.positive(value, "Serving weight") }
            if let value = ingredient.densityGramsPerML { try DecimalRules.positive(value, "Density") }
            for value in ingredient.conversions.values { try DecimalRules.positive(value, "Conversion") }
        }
        for lot in state.lots { try validateLot(lot); guard ingredients.contains(lot.ingredientID) else { throw DomainError("Lot references missing ingredient") } }
        for batch in state.batches {
            try validateBatch(batch)
            if let meal = batch.mealID { guard meals.contains(meal) else { throw DomainError("Batch references missing meal") } }
            for line in batch.actualIngredients { try DecimalRules.positive(line.quantity, "Actual ingredient quantity"); guard ingredients.contains(line.ingredientID), line.lotID == nil || lots.contains(line.lotID!) else { throw DomainError("Batch references missing ingredient or lot") } }
        }
        for meal in state.meals { if let batchID = meal.batchID { guard batches.contains(batchID) else { throw DomainError("Meal references missing batch") } } }
        var historicLots = lots, historicBatches = batches
        for receipt in state.receipts {
            guard !receipt.fingerprint.isEmpty else { throw DomainError("Empty operation fingerprint") }
            if let reversed = receipt.reversedBy { guard receipts.contains(reversed), state.transactions.contains(where: { $0.operationID == reversed && $0.reversesOperationID == receipt.id }) else { throw DomainError("Invalid reversal receipt") } }
            if let undo = receipt.undo {
                try unique(undo.lotsBefore.map(\.id)); try unique(undo.lotsAfter.map(\.id)); try unique(undo.batchesBefore.map(\.id)); try unique(undo.batchesAfter.map(\.id)); try unique(undo.mealsBefore.map(\.id)); try unique(undo.mealsAfter.map(\.id))
                for lot in undo.lotsBefore + undo.lotsAfter { try validateLot(lot); guard ingredients.contains(lot.ingredientID) else { throw DomainError("Undo references missing ingredient") } }
                for batch in undo.batchesBefore + undo.batchesAfter { try validateBatch(batch) }
                guard undo.consumptionIDs.allSatisfy({ id in state.consumptions.contains { $0.id == id && $0.operationID == receipt.id } }) else { throw DomainError("Undo references missing consumption") }
                historicLots.formUnion((undo.lotsBefore + undo.lotsAfter).map(\.id)); historicBatches.formUnion((undo.batchesBefore + undo.batchesAfter).map(\.id))
            }
        }
        for row in state.transactions {
            guard !row.quantity.isNaN, receipts.contains(row.operationID), row.ingredientID == nil || ingredients.contains(row.ingredientID!), row.lotID == nil || historicLots.contains(row.lotID!), row.batchID == nil || historicBatches.contains(row.batchID!), row.mealID == nil || meals.contains(row.mealID!) else { throw DomainError("Invalid ledger reference or quantity") }
            if let reversed = row.reversesOperationID { guard row.kind == .reversal, state.receipts.first(where: { $0.id == reversed })?.reversedBy == row.operationID else { throw DomainError("Invalid compensating ledger row") } }
            if row.kind != .reversal, state.receipts.first(where: { $0.id == row.operationID })?.reversedBy == nil {
                guard row.lotID == nil || lots.contains(row.lotID!), row.batchID == nil || batches.contains(row.batchID!) else { throw DomainError("Active ledger row references removed stock") }
            }
            switch row.kind {
            case .purchase: guard row.quantity >= 0 else { throw DomainError("Purchase quantity cannot be negative") }
            case .preparation, .consumption, .waste, .spoilage: guard row.quantity < 0 else { throw DomainError("Usage ledger quantity must be negative") }
            case .transfer: break // Nonzero container transfers must form a balanced pair below.
            case .adjustment, .reversal: break
            }
        }
        let containerTransfers = Set(state.transactions.filter { $0.kind == .transfer && $0.quantity != 0 }.map(\.operationID))
        for operationID in containerTransfers {
            let rows = state.transactions.filter { $0.operationID == operationID }
            guard rows.count == 2, rows.allSatisfy({ $0.kind == .transfer && $0.lotID == nil && $0.batchID != nil && $0.quantity != 0 }), rows[0].batchID != rows[1].batchID, rows[0].unit == rows[1].unit, rows[0].quantity == -rows[1].quantity else { throw DomainError("Prepared container transfers require a balanced pair of ledger rows") }
        }
        for log in state.consumptions {
            try log.validateConsumedDate()
            try DecimalRules.positive(log.portions, "Consumed portions"); try DecimalRules.nutrition(log.nutrition.values)
            if let quantity = log.quantity { try DecimalRules.positive(quantity, "Consumed quantity"); guard log.unit != nil else { throw DomainError("Consumed quantity needs a unit") } }
            guard receipts.contains(log.operationID), log.batchID == nil || historicBatches.contains(log.batchID!), log.mealID == nil || meals.contains(log.mealID!) else { throw DomainError("Invalid consumption reference") }
            guard log.reversed == (state.receipts.first(where: { $0.id == log.operationID })?.reversedBy != nil) else { throw DomainError("Consumption reversal must match its operation receipt") }
            guard state.transactions.contains(where: { $0.operationID == log.operationID && $0.kind == .consumption && $0.batchID == log.batchID && $0.mealID == log.mealID }) else { throw DomainError("Consumption is missing its corresponding ledger row") }
        }
    }
    private static func unique(_ ids: [String]) throws { guard ids.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }), Set(ids).count == ids.count else { throw DomainError("IDs must be nonempty and unique") } }
    private static func validateLot(_ lot: InventoryLot) throws {
        if let quantity = lot.originalQuantity { try DecimalRules.nonnegative(quantity, "Original lot quantity") }
        if let quantity = lot.remainingQuantity { try DecimalRules.nonnegative(quantity, "Remaining lot quantity") }
        guard (lot.confidence == .unknown) == (lot.remainingQuantity == nil) else { throw DomainError("Unknown stock must retain an unknown quantity") }
        if let price = lot.price { try DecimalRules.nonnegative(price, "Price") }
    }
    private static func validateBatch(_ batch: PreparedBatch) throws {
        try DecimalRules.positive(batch.originalPortions, "Original portions"); try DecimalRules.nonnegative(batch.remainingPortions, "Remaining portions")
        guard batch.remainingPortions <= batch.originalPortions, (batch.preparedQuantity == nil) == (batch.remainingQuantity == nil) else { throw DomainError("Invalid batch yield") }
        if let original = batch.preparedQuantity, let remaining = batch.remainingQuantity { try DecimalRules.positive(original, "Prepared yield"); try DecimalRules.nonnegative(remaining, "Remaining yield"); guard remaining <= original, (remaining == 0) == (batch.remainingPortions == 0) else { throw DomainError("Remaining weight and portions have inconsistent capacity") } }
        try DecimalRules.nutrition(batch.nutrition.values)
        if let known = batch.nutrition.knownValues { try DecimalRules.nutrition(known) }
        for input in batch.batchInputs ?? [] { try DecimalRules.positive(input.portions, "Batch input portions") }
    }
}
