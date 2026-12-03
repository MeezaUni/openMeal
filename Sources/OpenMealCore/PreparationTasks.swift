import Foundation

public enum PreparationTasks {
    public static func ordered(_ tasks: [PreparationTask]) -> [PreparationTask] {
        tasks.sorted {
            let left = try? DateRules.instant(date: $0.date, time: $0.time, timeZone: $0.timeZone)
            let right = try? DateRules.instant(date: $1.date, time: $1.time, timeZone: $1.timeZone)
            return (left ?? .distantFuture, $0.id) < (right ?? .distantFuture, $1.id)
        }
    }
    public static func localDate(_ date: Date, zone: String) -> String {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(identifier: zone); formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    public static func complete(state: inout StoreState, taskID: String, operationID: String) throws {
        try InventoryEngine.mutate(&state, operationID: operationID, fingerprint: try InventoryEngine.fingerprint("completeTask", taskID)) { next in
            guard let index = next.tasks.firstIndex(where: { $0.id == taskID }), !next.tasks[index].completed else { throw DomainError("Task is missing or already completed") }
            let task = next.tasks[index]
            if task.kind.lowercased().contains("defrost"), task.portionID == nil, task.batchID == nil,
               let recipeID = task.recipeID, let recipe = next.recipes.first(where: { $0.id == recipeID }) {
                let IDs = Set(recipe.ingredients.map(\.ingredientID))
                guard !next.lots.contains(where: { IDs.contains($0.ingredientID) && InventoryStock.hasStock($0) && $0.storage.localizedCaseInsensitiveContains("unconfirmed") }) else { throw DomainError("Confirm the actual food storage in lot details before completing this defrost check") }
            }
            guard task.batchRequirementID == nil || task.kind.lowercased().contains("defrost") else { throw DomainError("Confirm actual preparation to complete this batch task") }
            var stockID = task.batchID
            if let portion = task.portionID {
                guard let batch = next.batches.first(where: { $0.portionID == portion && $0.status == "available" && $0.remainingPortions > 0 }) else { throw DomainError("Prepare the named portion before transferring it") }
                stockID = batch.id
            }
            if task.kind.lowercased().contains("defrost"), let batchID = stockID {
                guard let batchIndex = next.batches.firstIndex(where: { $0.id == batchID }), next.batches[batchIndex].remainingPortions > 0 else { throw DomainError("The batch is no longer available") }
                let destination = task.toStorage ?? "Refrigerator"
                let before = next.batches[batchIndex].storage
                next.batches[batchIndex].storage = destination; next.batches[batchIndex].defrostedDate = localDate(.now, zone: next.settings.timeZone)
                next.transactions.append(.init(operationID: operationID, kind: .transfer, batchID: batchID, quantity: 0, unit: .count, reason: "Defrost transfer from \(before) to \(destination)"))
            } else {
                next.transactions.append(.init(operationID: operationID, kind: .transfer, quantity: 0, unit: .count, reason: "Explicit task completion: " + task.title))
            }
            next.tasks[index].completed = true; next.tasks[index].completionOperationID = operationID; next.schemaVersion = max(next.schemaVersion, 2)
        }
    }
    public static func undo(state: inout StoreState, taskID: String, reversalID: String) throws {
        guard let task = state.tasks.first(where: { $0.id == taskID }) else { throw DomainError("Task no longer exists") }
        if let receipt = state.receipts.first(where: { $0.id == reversalID }), receipt.fingerprint.hasPrefix("reverse:") {
            guard state.receipts.contains(where: { $0.reversedBy == reversalID && ($0.undo?.tasksAfter ?? []).contains(where: { $0.id == taskID }) }) else { throw DomainError("Reversal ID belongs to another task") }
            return
        }
        if let operation = task.completionOperationID {
            try InventoryEngine.reverse(state: &state, operationID: operation, reversalID: reversalID)
        } else {
            // Old task taps wrote only a Boolean. Undo that marker without inventing food.
            try InventoryEngine.mutate(&state, operationID: reversalID, fingerprint: try InventoryEngine.fingerprint("undoLegacyTask", taskID)) { next in
                guard let index = next.tasks.firstIndex(where: { $0.id == taskID }), next.tasks[index].completed else { throw DomainError("Task is not completed") }
                next.tasks[index].completed = false
                next.transactions.append(.init(operationID: reversalID, kind: .transfer, quantity: 0, unit: .count, reason: "Undo legacy task completion; no inventory had been recorded"))
            }
        }
    }
}

public enum BatchPlanning {
    public static func unpreparedServings(for mealID: String, state: StoreState) -> Decimal {
        guard let meal = state.meals.first(where: { $0.id == mealID }) else { return 0 }
        var linked = Set(state.batches.filter { $0.mealID == mealID && $0.effectiveStage == .readyToEat && $0.recipeSnapshot?.id == meal.recipeID }.map(\.id))
        if let primary = meal.batchID { linked.insert(primary) }
        var grew = true
        while grew {
            let previous = linked.count
            for batch in state.batches where batch.effectiveStage == .readyToEat && batch.recipeSnapshot?.id == meal.recipeID {
                if batch.parentBatchID.map(linked.contains) == true { linked.insert(batch.id) }
            }
            grew = linked.count > previous
        }
        let remaining = state.batches.filter { linked.contains($0.id) && $0.effectiveStage == .readyToEat && $0.status == "available" }.reduce(Decimal.zero) { $0 + $1.remainingPortions }
        let eaten = state.consumptions.filter { !$0.reversed && $0.mealID == mealID }.reduce(Decimal.zero) { $0 + $1.portions }
        return max(0, meal.servings - remaining - eaten)
    }
    public static func requirementID(of batch: PreparedBatch, in state: StoreState) -> String? {
        var current: PreparedBatch? = batch, visited = Set<String>()
        while let value = current, visited.insert(value.id).inserted {
            if let requirement = value.requirementID { return requirement }
            current = state.batches.first { $0.id == value.parentBatchID }
        }
        return nil
    }
    public static func uses(for recipe: Recipe, servings: Decimal, mealID: String?, state: StoreState) throws -> [BatchInputUse] {
        var pool = Dictionary(uniqueKeysWithValues: state.batches.map { ($0.id,$0.remainingPortions) }), uses: [String:Decimal] = [:]
        for input in recipe.batchInputs ?? [] {
            var remaining = input.portions * servings / recipe.servings
            let planned = mealID.flatMap { id in state.meals.first { $0.id == id }?.portionIDs } ?? []
            let candidates = state.batches.filter { batch in
                batch.status == "available" && batch.effectiveStage == .rawMarinated && batch.recipeSnapshot?.id == input.recipeID &&
                (input.requirementID == nil || requirementID(of: batch, in: state) == input.requirementID) &&
                (batch.assignedMealID == nil || batch.assignedMealID == mealID) &&
                (planned.isEmpty || batch.portionID.map(planned.contains) == true)
            }.sorted { ($0.useByDate ?? "9999-12-31",$0.id) < ($1.useByDate ?? "9999-12-31",$1.id) }
            for batch in candidates where remaining > 0 {
                let used = min(remaining, pool[batch.id] ?? 0)
                if used > 0 { uses[batch.id,default:0] += used; pool[batch.id,default:0] -= used; remaining -= used }
            }
            guard remaining == 0 else { throw DomainError("Prepare the required \(state.recipes.first { $0.id == input.recipeID }?.name ?? input.recipeID) portions first") }
        }
        return uses.keys.sorted().map { .init(batchID: $0, portions: uses[$0]!) }
    }
}
