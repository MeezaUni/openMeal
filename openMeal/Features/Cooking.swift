import SwiftUI
import UIKit
import OpenMealCore

struct CookingView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe
    let mealID: String?
    var requestedServings: Decimal? = nil
    var requirementID: String? = nil
    @State private var actual: [RecipeIngredient] = []
    @State private var amounts: [String: String] = [:]
    @State private var checked: Set<String> = []
    @State private var step = 0
    @State private var portions = "1"
    @State private var yield = ""
    @State private var useBy = ""
    @State private var storage = "Refrigerator"
    @State private var batchID = UUID().uuidString
    @State private var operationID = UUID().uuidString
    @State private var prepared = false
    @State private var confirm = false
    var body: some View {
        NavigationStack {
            Form {
                if prepared {
                    Section { Label("Preparation saved", systemImage: "checkmark.circle.fill"); Text("Ingredients have been deducted once. Log consumption separately when you eat."); NavigationLink("Log consumption / store leftovers") { BatchDetail(id: batchID) } }
                } else {
                    Section("Actual ingredients") {
                        ForEach(actual) { line in
                            VStack(alignment: .leading, spacing: 8) {
                                Button { if checked.contains(line.id) { checked.remove(line.id) } else { checked.insert(line.id) } } label: { Label(store.ingredient(line.ingredientID)?.name ?? line.ingredientID, systemImage: checked.contains(line.id) ? "checkmark.circle.fill" : "circle").font(.title3) }.tint(.primary).frame(minHeight: 44)
                                HStack { TextField("Actual quantity", text: Binding(get: { amounts[line.id] ?? "" }, set: { amounts[line.id] = $0 })).keyboardType(.decimalPad).accessibilityLabel("Actual quantity for \(store.ingredient(line.ingredientID)?.name ?? "ingredient")"); Text(line.unit.rawValue) }
                                Picker("Inventory lot", selection: Binding(get: { actual.first(where: { $0.id == line.id })?.lotID ?? "" }, set: { lotID in if let i = actual.firstIndex(where: { $0.id == line.id }) { actual[i].lotID = lotID.isEmpty ? nil : lotID } })) {
                                    Text("First expiring available").tag("")
                                    ForEach(usableLots(for: line)) { lot in Text("\(Format.lotQuantity(lot)) · \(lot.storage) · \(lot.expiryDate ?? "no expiry")").tag(lot.id) }
                                }
                                Text(line.preparation ?? "").font(.caption)
                                if line.optional { Text("Optional · enter 0 to omit").font(.caption).foregroundStyle(.secondary) }
                            }
                        }
                    }
                    if !recipe.steps.isEmpty {
                        Section("Step \(step + 1) of \(recipe.steps.count)") {
                            let current = recipe.steps[step]
                            Text(current.text).font(.title2).fixedSize(horizontal: false, vertical: true)
                            if let temperature = current.temperatureC { Label("\(Format.number(temperature)) °C", systemImage: "thermometer.medium") }
                            if let seconds = current.timerSeconds { Button("Start \(seconds) second timer", systemImage: "timer") { store.commit { $0.timers.append(CookingTimer(title: "\(recipe.name) · Step \(step + 1)", duration: TimeInterval(seconds))) } } }
                            HStack { Button("Previous") { step -= 1 }.disabled(step == 0).frame(minWidth: 44, minHeight: 44); Spacer(); Button("Next") { step += 1 }.disabled(step == recipe.steps.count - 1).frame(minWidth: 44, minHeight: 44) }.buttonStyle(.borderless)
                        }
                    }
                    TimerList()
                    if let safety = recipe.safety { Section("Safety") { Text(safety) } }
                    Section("Preparation result") { NumericField(title: "Prepared portions", text: $portions); NumericField(title: "Total prepared weight, g (optional)", text: $yield); TextField("Storage", text: $storage); TextField("Use by YYYY-MM-DD (optional)", text: $useBy); Button("Commit preparation", systemImage: "checkmark") { confirm = true }.fontWeight(.semibold) }
                }
            }.operationErrors().keyboardDismissal().navigationTitle(recipe.name).toolbar { ToolbarItem(placement: .cancellationAction) { Button(prepared ? "Done" : "Close") { dismiss() } } }
                .confirmationDialog("Deduct actual ingredients and save this preparation?", isPresented: $confirm, titleVisibility: .visible) { Button("Save preparation") { commitPreparation() }; Button("Cancel", role: .cancel) {} } message: { Text("Insufficient or unknown inventory requires reconciliation. No nutrition is logged until consumption.") }
        }.onAppear {
            if actual.isEmpty {
                let servings = requestedServings ?? mealID.flatMap { store.meal($0)?.servings } ?? recipe.servings
                let scale = servings / recipe.servings
                actual = recipe.ingredients.map { line in var copy = line; copy.quantity *= scale; return copy }
                for line in actual { amounts[line.id] = Format.input(line.quantity) }; portions = Format.input(servings)
            }

            UIApplication.shared.isIdleTimerDisabled = store.state.settings.keepScreenAwake
        }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
    private func usableLots(for line: RecipeIngredient) -> [InventoryLot] {
        guard let ingredient = store.ingredient(line.ingredientID) else { return [] }
        return store.state.lots.filter { (try? InventoryStock.knownQuantity(of: $0, ingredient: ingredient, unit: line.unit)) != nil }
    }
    private func commitPreparation() {
        let success = store.commit { state in
            let preparedLines = try CookingDraft.actualIngredients(lines: actual, amounts: amounts)
            let count = try Format.decimal(portions); let weight = try Format.optional(yield)
            let batch = PreparedBatch(id: batchID, name: recipe.name, recipeSnapshot: recipe, actualIngredients: preparedLines, originalPortions: count, remainingPortions: count, preparedQuantity: weight, remainingQuantity: weight, nutrition: try NutritionEngine.estimate(preparedLines, ingredients: state.ingredients), storage: try Format.nonempty(storage, field: "Storage"), useByDate: useBy.isEmpty ? nil : useBy, imageID: recipe.imageID, mealID: mealID, requirementID: requirementID)
            try InventoryEngine.prepare(state: &state, batch: batch, operationID: operationID)
        }
        if success { prepared = true; UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

struct TimerList: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        if !store.state.timers.filter({ !$0.cancelled }).isEmpty {
            Section("Timers") {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    ForEach(store.state.timers.filter { !$0.cancelled }) { timer in
                        VStack(alignment: .leading) {
                            Text(timer.title)
                            Text(timer.remaining(at: context.date) <= 0 ? "Finished" : "\(Int(timer.remaining(at: context.date))) seconds\(timer.deadline == nil ? " · paused" : "")").font(.title2.monospacedDigit())
                            HStack {
                                if timer.remaining(at: context.date) > 0 { Button(timer.deadline == nil ? "Resume" : "Pause") { store.commit { state in if let i = state.timers.firstIndex(where: { $0.id == timer.id }) { if state.timers[i].deadline == nil { state.timers[i].resume(at: .now) } else { state.timers[i].pause(at: .now) } } } } }
                                Spacer(); Button("Cancel", role: .destructive) { store.commit { state in if let i = state.timers.firstIndex(where: { $0.id == timer.id }) { state.timers[i].cancel() } } }
                            }.buttonStyle(.borderless).frame(minHeight: 44)
                        }
                    }
                }
            }
        }
    }
}

enum CookingDraft {
    static func actualIngredients(lines: [RecipeIngredient], amounts: [String: String]) throws -> [RecipeIngredient] {
        try lines.compactMap { line in
            let quantity = try Format.decimal(amounts[line.id] ?? "", allowZero: line.optional)
            if line.optional && quantity == 0 { return nil }
            var result = line; result.quantity = quantity; return result
        }
    }
}

struct BatchList: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        List {
            Section { NavigationLink("Prepare a recipe", destination: RecipeList()) }
            ForEach(store.state.batches) { batch in NavigationLink { BatchDetail(id: batch.id) } label: { VStack(alignment: .leading) { Text(batch.name); Text("\(Format.number(batch.remainingPortions)) portions · \(batch.storage)").font(.caption).foregroundStyle(.secondary); if let date = batch.useByDate { Text("Use by \(date)").font(.caption) } } } }
        }.navigationTitle("Prepared food")
    }
}
struct BatchDetail: View {
    @Environment(AppStore.self) private var store
    let id: String
    @State private var amount = ""
    @State private var wasted = ""
    @State private var spoiled = false
    @State private var destination = ""
    @State private var byWeight = false
    @State private var consumeID = UUID().uuidString
    @State private var wasteID = UUID().uuidString
    @State private var selectedMeal = ""
    @State private var transferID = UUID().uuidString
    @State private var defrostID = UUID().uuidString
    @State private var consuming = false
    @State private var wasting = false
    @State private var creatingContainer = false
    var body: some View {
        if let batch = store.batch(id) {
            Form {
                Section("Remaining") {
                    LabeledContent("Portions", value: Format.number(batch.remainingPortions))
                        .accessibilityElement(children: .ignore).accessibilityLabel("Remaining portions").accessibilityValue(Format.number(batch.remainingPortions)).accessibilityIdentifier("batch-remaining-portions")
                    if let weight = batch.remainingQuantity { LabeledContent("Weight", value: "\(Format.number(weight)) \(batch.unit.rawValue)") }
                    LabeledContent("Storage", value: batch.storage); LabeledContent("Use by", value: batch.useByDate ?? "Not set"); NutritionSummary(nutrition: batch.nutrition); Text("Nutrition above describes the original complete batch.").font(.caption)
                }
                Section("Actual ingredients used") {
                    ForEach(batch.actualIngredients) { line in LabeledContent(store.ingredient(line.ingredientID)?.name ?? line.ingredientID, value: "\(Format.number(line.quantity)) \(line.unit.rawValue) · \(line.basis.rawValue)") }
                    if let recipe = batch.recipeSnapshot { NavigationLink("Recipe saved with this batch") { RecipeDetail(id: recipe.id, snapshot: recipe) } }
                }
                Section("Log consumption") {
                    if batch.preparedQuantity != nil { Toggle("Measure by weight", isOn: $byWeight) }
                    Picker("Destination meal", selection: $selectedMeal) {
                        Text("Unplanned consumption").tag("")
                        ForEach(store.state.meals.filter { $0.recipeID == batch.recipeSnapshot?.id && $0.status != .skipped }) { meal in Text("\(meal.date) \(meal.time) · \(meal.name)\(meal.status == .consumed ? " · completed" : "")").tag(meal.id) }
                    }
                    NumericField(title: byWeight ? "Consumed \(batch.unit.rawValue)" : "Consumed portions", text: $amount)
                    Button("Log consumed food", systemImage: "fork.knife") { consuming = true }.disabled(batch.remainingPortions <= 0)
                }
                Section("Waste / shared food") { NumericField(title: byWeight ? "Quantity in \(batch.unit.rawValue)" : "Portions", text: $wasted); Toggle("Spoiled food", isOn: $spoiled); Button(spoiled ? "Record spoilage" : "Record waste / food given away", role: .destructive) { wasting = true }; Text("Food removed here does not count as consumed nutrition.").font(.caption).foregroundStyle(.secondary) }
                Section("Storage") {
                    Button("Separate into named container", systemImage: "shippingbox") { creatingContainer = true }.disabled(batch.remainingPortions <= 0 || batch.status != "available")
                    TextField("New storage location", text: $destination)
                    Button("Transfer") { if store.commit({ try InventoryEngine.transfer(state: &$0, lotID: nil, batchID: id, storage: destination, operationID: transferID) }) { destination = "" } }
                    Button("Mark defrosted") { store.commit { state in
                        try InventoryEngine.transfer(state: &state, lotID: nil, batchID: id, storage: "Refrigerator", operationID: defrostID, defrostedDate: Format.date(.now, zone: state.settings.timeZone))
                    } }
                }
                Section("History") { ForEach(store.state.transactions.filter { $0.batchID == id }) { TransactionRow(transaction: $0) } }
            }.keyboardDismissal().navigationTitle(batch.name)
                .sheet(isPresented: $creatingContainer) { NativeContainerEditor(batchID: id) }
                .confirmationDialog("Log consumption?", isPresented: $consuming, titleVisibility: .visible) { Button("Confirm consumption") {
                    if store.commit({ state in
                        if !selectedMeal.isEmpty, state.meals.first(where: { $0.id == selectedMeal })?.batchID == nil { try InventoryEngine.assignBatch(state: &state, batchID: id, mealID: selectedMeal, operationID: consumeID + "-assign") }
                        if byWeight { try InventoryEngine.consumeWeight(state: &state, batchID: id, quantity: Format.decimal(amount), operationID: consumeID, mealID: selectedMeal.isEmpty ? nil : selectedMeal) } else { try InventoryEngine.consume(state: &state, batchID: id, portions: Format.decimal(amount), mealID: selectedMeal.isEmpty ? nil : selectedMeal, operationID: consumeID) } }) { consumeID = UUID().uuidString; amount = "" }
                } }
                .onAppear { if let mealID = batch.mealID, store.meal(mealID)?.status != .consumed { selectedMeal = mealID } }
                .onChange(of: destination) { _, _ in transferID = UUID().uuidString }
                .onChange(of: spoiled) { _, _ in wasteID = UUID().uuidString }
                .onChange(of: batch.storage) { _, location in if location != "Refrigerator" { defrostID = UUID().uuidString } }
                .confirmationDialog("Remove food without logging nutrition?", isPresented: $wasting, titleVisibility: .visible) { Button("Confirm removal", role: .destructive) {
                    if store.commit({ state in if byWeight { try InventoryEngine.waste(state: &state, batchID: id, lotID: nil, quantity: Format.decimal(wasted), unit: batch.unit, operationID: wasteID, isSpoilage: spoiled) } else { try InventoryEngine.wastePortions(state: &state, batchID: id, portions: Format.decimal(wasted), operationID: wasteID, isSpoilage: spoiled) } }) { wasteID = UUID().uuidString; wasted = "" }
                } }
        }
    }
}

enum NativeContainerDraft {
    static func apply(state: inout StoreState, batchID: String, containerID: String, name: String, amount: String, byWeight: Bool, storage: String, operationID: String) throws {
        let containerName = try Format.nonempty(name, field: "Container name")
        let location = try Format.nonempty(storage, field: "Storage")
        let quantity = try Format.decimal(amount)
        if byWeight {
            try InventoryEngine.splitBatchWeight(state: &state, batchID: batchID, containerID: containerID, name: containerName, quantity: quantity, storage: location, operationID: operationID)
        } else {
            try InventoryEngine.splitBatch(state: &state, batchID: batchID, containerID: containerID, name: containerName, portions: quantity, storage: location, operationID: operationID)
        }
    }
}

struct NativeContainerEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let batchID: String
    @State private var name = ""
    @State private var amount = ""
    @State private var storage = ""
    @State private var byWeight = false
    @State private var initialized = false
    @State private var confirm = false
    @State private var containerID = UUID().uuidString
    @State private var operationID = UUID().uuidString
    var body: some View {
        SheetFrame(title: "Separate container", save: { confirm = true }) {
            Form {
                if let batch = store.batch(batchID) {
                    Section("Available prepared food") {
                        Text(batch.name).font(.headline)
                        LabeledContent("Portions", value: Format.number(batch.remainingPortions))
                        if let quantity = batch.remainingQuantity { LabeledContent("Quantity", value: "\(Format.number(quantity)) \(batch.unit.rawValue)") }
                    }
                    Section("New container") {
                        TextField("Container name", text: $name)
                        TextField("Storage location", text: $storage)
                        if batch.preparedQuantity != nil { Toggle("Measure by weight", isOn: $byWeight) }
                        NumericField(title: byWeight ? "Quantity (\(batch.unit.rawValue))" : "Portions", text: $amount)
                        Text("The selected prepared food moves out of this batch. Log consumption separately when you eat it.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else { Text("This batch no longer exists. Close this form and choose an available batch.").foregroundStyle(.secondary) }
            }
        }.onAppear {
            guard !initialized else { return }; initialized = true
            if let batch = store.batch(batchID) { name = batch.name + " container"; storage = batch.storage }
        }
        .confirmationDialog("Move prepared food into this container?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Create container") {
                if store.commit({ try NativeContainerDraft.apply(state: &$0, batchID: batchID, containerID: containerID, name: name, amount: amount, byWeight: byWeight, storage: storage, operationID: operationID) }) { dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("\(name) · \(amount) \(byWeight ? (store.batch(batchID)?.unit.rawValue ?? "") : "portions") · \(storage)") }
    }
}
