import SwiftUI
import OpenMealCore

/// A sheet draft is read only until its explicit save. Compound assignment/intake is staged together.
enum NativeMealConsumptionDraft {
    static func defaultPortions(state: StoreState, batchID: String, mealID: String?) -> Decimal? {
        guard mealID != nil else { return nil }
        return maximumPortions(state: state, batchID: batchID, mealID: mealID)
    }

    static func maximumPortions(state: StoreState, batchID: String, mealID: String?) -> Decimal? {
        guard let batch = state.batches.first(where: { $0.id == batchID }), batch.status == "available", batch.effectiveStage == .readyToEat, batch.remainingPortions > 0 else { return nil }
        guard let mealID else { return batch.remainingPortions }
        guard let meal = state.meals.first(where: { $0.id == mealID }), meal.status != .skipped,
              batch.assignedMealID == nil || batch.assignedMealID == mealID,
              batch.recipeSnapshot?.id == meal.recipeID || meal.batchID == batchID else { return nil }
        if meal.batchID == nil && ![MealState.planned, .preparing, .rescheduled].contains(meal.status) { return nil }
        let eaten = state.consumptions.filter { !$0.reversed && $0.mealID == mealID }.reduce(Decimal.zero) { $0 + $1.portions }
        let available = min(max(0, meal.servings - eaten), batch.remainingPortions)
        return available > 0 ? available : nil
    }

    static func save(state: inout StoreState, batchID: String, mealID: String?, amount: String, date: Date, timeZone: String, operationID: String, byWeight: Bool = false, allowExtra: Bool = false) throws {
        let enteredAmount = try Format.decimal(amount)
        let day = Format.date(date, zone: timeZone)
        var staged = state
        // Let the engine verify an existing receipt's fingerprint even after a full serving depleted the batch.
        if !staged.receipts.contains(where: { $0.id == operationID }) {
            guard let plannedMaximum = maximumPortions(state: staged, batchID: batchID, mealID: mealID), let batch = staged.batches.first(where: { $0.id == batchID }) else { throw DomainError("This meal has no available ready food.") }
            let maximum = allowExtra ? batch.remainingPortions : plannedMaximum
            if byWeight {
                guard let yield = batch.preparedQuantity, yield > 0, let remaining = batch.remainingQuantity,
                      enteredAmount <= remaining, (enteredAmount == remaining && maximum == batch.remainingPortions) || enteredAmount * batch.originalPortions <= maximum * yield else { throw DomainError("Choose an amount within the ready food and this meal's remaining servings.") }
            } else if enteredAmount > maximum { throw DomainError("Choose an amount within the ready food and this meal's remaining servings.") }
            if let mealID, staged.meals.first(where: { $0.id == mealID })?.batchID == nil {
                try InventoryEngine.assignBatch(state: &staged, batchID: batchID, mealID: mealID, operationID: operationID + "-assign")
            }
        }
        if byWeight {
            try InventoryEngine.consumeWeight(state: &staged, batchID: batchID, quantity: enteredAmount, operationID: operationID, mealID: mealID, consumedDate: day, consumedTimeZone: timeZone)
        } else {
            try InventoryEngine.consume(state: &staged, batchID: batchID, portions: enteredAmount, mealID: mealID, operationID: operationID, consumedDate: day, consumedTimeZone: timeZone)
        }
        state = staged
    }
}

struct MealConsumptionEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let batchID: String
    var mealID: String? = nil
    @State private var amount = ""
    @State private var date = Date.now
    @State private var byWeight = false
    @State private var initialized = false
    @State private var operationID = UUID().uuidString
    private var batch: PreparedBatch? { store.batch(batchID) }
    private var meal: ScheduledMeal? { mealID.flatMap(store.meal) }
    private var zone: String { store.state.settings.timeZone }
    var body: some View {
        SheetFrame(title: "Date & amount", saveTitle: "Save meal", save: save) {
            Form {
                if let batch {
                    Section {
                        Text(meal?.name ?? batch.name).font(.headline)
                        if meal?.name != batch.name { Text(batch.name).foregroundStyle(.secondary) }
                    }
                    Section("When did you eat this?") { EatenDatePicker(selection: $date, timeZone: zone, plannedDate: meal?.date) }
                    Section("How much did you eat?") {
                        if batch.preparedQuantity != nil && batch.remainingQuantity != nil {
                            Toggle("Enter by weight or volume", isOn: $byWeight).accessibilityIdentifier("meal-consume-by-weight")
                                .onChange(of: byWeight) { _, value in amount = value ? "" : Format.input(NativeMealConsumptionDraft.defaultPortions(state: store.state, batchID: batchID, mealID: mealID)) }
                        }
                        NumericField(title: byWeight ? "Amount eaten (" + batch.unit.rawValue + ")" : "Servings eaten", text: $amount)
                            .accessibilityIdentifier(byWeight ? "meal-consumed-weight" : "meal-consumed-portions")
                        if let maximum = NativeMealConsumptionDraft.maximumPortions(state: store.state, batchID: batchID, mealID: mealID) {
                            Text(mealID == nil ? "\(Format.number(maximum)) servings available." : "Planned remainder: \(Format.number(maximum)) servings. Food available: \(Format.number(batch.remainingPortions)) servings.").font(.footnote).foregroundStyle(.secondary)
                            if byWeight, let remaining = batch.remainingQuantity {
                                Text("\(Format.number(remaining)) \(batch.unit.rawValue) available.").font(.footnote).foregroundStyle(.secondary)
                            }
                            if mealID != nil, let entered = try? Format.decimal(amount) {
                                let portions = byWeight ? batch.preparedQuantity.map { entered == batch.remainingQuantity ? batch.remainingPortions : entered * batch.originalPortions / $0 } : entered
                                if let portions, portions > maximum { Text("This is more than planned. Save the amount you actually ate.").font(.footnote).foregroundStyle(.secondary) }
                            }
                        } else { Text("No ready food remains for this meal. Raw marinated food needs cooking first.").foregroundStyle(.secondary) }
                        if let enteredAmount = try? Format.decimal(amount) {
                            if byWeight, let yield = batch.preparedQuantity, let remaining = batch.remainingQuantity, enteredAmount <= remaining {
                                MealNutritionLine(estimate: NutritionEngine.scale(batch.nutrition, numerator: enteredAmount, denominator: yield))
                            } else if !byWeight && enteredAmount <= batch.remainingPortions {
                                MealNutritionLine(estimate: NutritionEngine.scale(batch.nutrition, numerator: enteredAmount, denominator: batch.originalPortions))
                            }
                        }
                    }
                    Section { Text("Save meal records eating on the selected day. Cooking has already accounted for the ingredients.").font(.footnote).foregroundStyle(.secondary) }
                } else { Text("This prepared food is no longer available.") }
            }
        }.onAppear {
            guard !initialized else { return }; initialized = true
            amount = Format.input(NativeMealConsumptionDraft.defaultPortions(state: store.state, batchID: batchID, mealID: mealID))
        }
    }
    private func save() {
        if store.commit({ try NativeMealConsumptionDraft.save(state: &$0, batchID: batchID, mealID: mealID, amount: amount, date: date, timeZone: zone, operationID: operationID, byWeight: byWeight, allowExtra: true) }) { dismiss() }
    }
}

struct FoodHistoryRow: View {
    @Environment(AppStore.self) private var store
    let log: ConsumptionLog
    @State private var editingDate = false
    @State private var undoID = UUID().uuidString
    @State private var confirmingUndo = false
    @State private var confirmingUndo = false
    private var zone: String { log.consumedTimeZone ?? store.state.settings.timeZone }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(log.name).font(.headline)
            Text("Eaten " + FriendlyFormat.dayLabel(log.effectiveDate(timeZone: zone), zone: zone))
                .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("consumption-date-" + log.id)
                .accessibilityValue(log.effectiveDate(timeZone: zone))
            MealNutritionLine(estimate: log.nutrition)
            HStack(spacing: 20) {
                Button("Change date", systemImage: "calendar") { editingDate = true }.frame(minHeight: 44).accessibilityIdentifier("change-consumption-date-" + log.id)
                Button("Undo", role: .destructive) { confirmingUndo = true }.frame(minHeight: 44).accessibilityIdentifier("undo-consumption-" + log.id)
            }.buttonStyle(.borderless).frame(minHeight: 44)
            DisclosureGroup("Food details") {
                LabeledContent("Servings eaten", value: Format.number(log.portions))
                if let quantity = log.quantity, let unit = log.unit { LabeledContent("Amount eaten", value: "\(Format.number(quantity)) \(unit.rawValue)") }
                LabeledContent("Entered", value: FriendlyFormat.date(log.timestamp, zone: zone) + " · " + Format.time(log.timestamp, zone: zone))
                Text("Time zone: " + zone).font(.caption).foregroundStyle(.secondary)
                NutritionSummary(nutrition: log.nutrition, context: "Recorded food")
            }.accessibilityIdentifier("food-details-" + log.id)
        }.accessibilityElement(children: .contain).accessibilityIdentifier("consumption-log-" + log.id)
            .sheet(isPresented: $editingDate) { ConsumptionDateEditor(logID: log.id) }
            .confirmationDialog("Undo this food record?", isPresented: $confirmingUndo, titleVisibility: .visible) {
                Button("Undo food record", role: .destructive) { store.commit { try InventoryEngine.reverse(state: &$0, operationID: log.operationID, reversalID: undoID) } }
            } message: { Text(log.external ? "This removes the food record. Your pantry stays the same." : "This removes the recorded eating and returns the food to its prepared container. The original cooking stays recorded.") }
            .confirmationDialog("Undo this food record?", isPresented: $confirmingUndo, titleVisibility: .visible) {
                Button("Undo food record", role: .destructive) { store.commit { try InventoryEngine.reverse(state: &$0, operationID: log.operationID, reversalID: undoID) } }
            } message: { Text("This removes it from food history and returns prepared food to its batch when applicable.") }
    }
}
