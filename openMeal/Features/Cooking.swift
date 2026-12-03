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
    var preparationTaskID: String? = nil
    @State private var initialized = false
    @State private var stockAmounts: [String: String] = [:]
    @State private var batchInputs: [BatchInputUse] = []
    @State private var inputAmounts: [Int: String] = [:]
    @State private var portionWeights: [String: String] = [:]
    @State private var portionStorage: [String: String] = [:]
    private var plannedPortions: [PlannedPortion] { store.state.batchRequirements.first { $0.id == requirementID }?.portions ?? [] }
    private var rawMarinade: Bool { recipe.stage == .rawMarinated }
    @State private var actual: [RecipeIngredient] = []
    @State private var replacingLine: RecipeIngredient?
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
                    Section {
                        Label("Preparation saved", systemImage: "checkmark.circle.fill")
                        Text(rawMarinade ? "Raw marinated stock saved. Cook these portions before eating." : "Ingredients have been deducted once. Log consumption separately when you eat.")
                        if rawMarinade {
                            NavigationLink("View raw marinated portions") { BatchDetail(id: batchID) }
                            ForEach(store.state.batches.filter { $0.parentBatchID == batchID }) { portion in
                                NavigationLink { BatchDetail(id: portion.id) } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(portion.name)
                                        Text("\(Format.number(portion.remainingPortions)) portions - \(portion.storage)").font(.caption)
                                        if let weight = portion.remainingQuantity { Text("Measured quantity: \(Format.input(weight)) \(portion.unit.rawValue)").font(.caption) }
                                        if let raw = portion.rawProteinGrams { Text("Original raw protein: \(Format.input(raw)) g, excluding marinade").font(.caption) }
                                    }
                                }
                            }
                        } else { NavigationLink("Log consumption / store leftovers") { BatchDetail(id: batchID) } }
                    }
                } else {
                    Section("Actual ingredients") {
                        ForEach(actual) { line in
                            VStack(alignment: .leading, spacing: 8) {
                                Button { if checked.contains(line.id) { checked.remove(line.id) } else { checked.insert(line.id) } } label: { Label(store.ingredient(line.ingredientID)?.name ?? line.ingredientID, systemImage: checked.contains(line.id) ? "checkmark.circle.fill" : "circle").font(.title3) }.tint(.primary).frame(minHeight: 44)
                                HStack { TextField("Actual quantity", text: Binding(get: { amounts[line.id] ?? "" }, set: { amounts[line.id] = $0 })).keyboardType(.decimalPad).accessibilityLabel("Actual quantity for \(store.ingredient(line.ingredientID)?.name ?? "ingredient")"); Text(line.unit.rawValue) }
                                if CookingDraft.canReplace(line: line, recipe: recipe) {
                                    Button("Replace for this preparation", systemImage: "arrow.triangle.2.circlepath") { replacingLine = line }
                                        .accessibilityIdentifier("cooking-replace-\(line.id)")
                                } else {
                                    Text("The raw protein is linked to named marinade portions. Prepare a separate recipe to use another protein.").font(.caption).foregroundStyle(.secondary)
                                }
                                if let ingredient = store.ingredient(line.ingredientID) {
                                    Text(Format.stockSummary(InventoryStock.summary(for: ingredient, lots: store.state.lots.filter { line.lotID == nil || $0.id == line.lotID }, unit: line.unit)))
                                        .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("cooking-stock-\(line.id)")
                                }
                                if line.requiresStockMeasurement == true {
                                    HStack {
                                        NumericField(title: "Whole ingredient stock used", text: Binding(get: { stockAmounts[line.id] ?? "" }, set: { stockAmounts[line.id] = $0 }))
                                        Text(line.unit.rawValue)
                                    }
                                    Text("Weigh the whole ingredient used. The edible quantity above is for nutrition; no juice yield is assumed.").font(.caption).foregroundStyle(.secondary)
                                }
                                Picker("Inventory lot", selection: Binding(get: { actual.first(where: { $0.id == line.id })?.lotID ?? "" }, set: { lotID in if let i = actual.firstIndex(where: { $0.id == line.id }) { actual[i].lotID = lotID.isEmpty ? nil : lotID } })) {
                                    Text("First expiring available").tag("")
                                    ForEach(usableLots(for: line)) { lot in Text("\(Format.lotQuantity(lot)) · \(lot.storage) · \(lot.expiryDate ?? "no expiry")").tag(lot.id) }
                                }
                                Text(line.preparation ?? "").font(.caption)
                                if line.optional { Text("Optional · enter 0 to omit").font(.caption).foregroundStyle(.secondary) }
                            }.buttonStyle(.borderless)
                        }
                    }
                    Section("Actual preparation nutrition") {
                        if let nutrition = actualNutrition {
                            NutritionSummary(nutrition: nutrition).accessibilityIdentifier("cooking-actual-nutrition")
                        } else {
                            Text("Enter valid actual quantities to calculate nutrition.").foregroundStyle(.secondary)
                        }
                        Text("Calculated from the ingredients and source portions used in this preparation. The saved recipe stays unchanged.").font(.caption).foregroundStyle(.secondary)
                        Text(stockReview).font(.caption).accessibilityIdentifier("cooking-stock-review")
                    }
                    if !(recipe.batchInputs ?? []).isEmpty {
                        Section("Actual raw marinated portions") {
                            Text("Review the actual source portions used. Saving transforms this raw stock into ready food.").font(.footnote)
                            if batchInputs.isEmpty { Text("No eligible prepared portions available. Prepare the required marinade first.").foregroundStyle(.secondary) }
                            ForEach(Array(batchInputs.enumerated()), id: \.offset) { index, use in
                                Picker("Source portion", selection: Binding(get: { batchInputs[index].batchID }, set: { batchInputs[index].batchID = $0 })) {
                                    ForEach(sourceBatches(for: use)) { batch in Text("\(batch.name) · \(Format.number(batch.remainingPortions)) portions · \(batch.storage)").tag(batch.id) }
                                }
                                if let source = store.batch(use.batchID) {
                                    LabeledContent("Actual current storage", value: source.storage)
                                    if let grams = source.rawProteinGrams { LabeledContent("Original raw protein", value: "\(Format.input(grams)) g, excluding marinade") }
                                }
                                NumericField(title: "Actual portions from source \(index + 1)", text: Binding(get: { inputAmounts[index] ?? "" }, set: { inputAmounts[index] = $0 }))
                            }
                        }
                    }
                    if !plannedPortions.isEmpty {
                        Section("Actual portion records") {
                            ForEach(plannedPortions) { portion in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(portion.id).font(.headline)
                                    if let raw = portion.rawProteinGrams { Text("\(Format.input(raw)) g original raw protein, excluding marinade weight").font(.caption) }
                                    if let meal = portion.mealID.flatMap({ store.meal($0) }) { Text("\(meal.date) \(meal.time) · \(meal.name)").font(.caption) }
                                    NumericField(title: "Measured portion weight including marinade, g (optional)", text: Binding(get: { portionWeights[portion.id] ?? "" }, set: { portionWeights[portion.id] = $0 }))
                                    TextField("Actual storage", text: Binding(get: { portionStorage[portion.id] ?? portion.storage }, set: { portionStorage[portion.id] = $0 }))
                                }
                            }
                        }
                    }
                    if !recipe.steps.isEmpty {
                        Section("Step \(step + 1) of \(recipe.steps.count)") {
                            let current = recipe.steps[step]
                            Text(current.text).font(.title2).fixedSize(horizontal: false, vertical: true)
                            if let temperature = current.temperatureC { Label("\(Format.number(temperature)) °C", systemImage: "thermometer.medium") }
                            if let seconds = current.timerSeconds { Button("Start \(Format.duration(seconds)) timer", systemImage: "timer") { store.commit { $0.timers.append(CookingTimer(title: "\(recipe.name) · Step \(step + 1)", duration: TimeInterval(seconds))) } } }
                            HStack { Button("Previous") { step -= 1 }.disabled(step == 0).frame(minWidth: 44, minHeight: 44); Spacer(); Button("Next") { step += 1 }.disabled(step == recipe.steps.count - 1).frame(minWidth: 44, minHeight: 44) }.buttonStyle(.borderless)
                        }
                    }
                    TimerList()
                    if let safety = recipe.safety { Section("Safety") { Text(safety) } }
                    Section("Preparation result") { NumericField(title: "Prepared portions", text: $portions); NumericField(title: "Total prepared weight, g (optional)", text: $yield); TextField("Storage", text: $storage); TextField("Use by YYYY-MM-DD (optional)", text: $useBy); Button("Commit preparation", systemImage: "checkmark") { confirm = true }.fontWeight(.semibold) }
                }
            }.operationErrors().keyboardDismissal().navigationTitle(recipe.name).toolbar { ToolbarItem(placement: .cancellationAction) { Button(prepared ? "Done" : "Close") { dismiss() } } }
                .confirmationDialog("Deduct actual ingredients and save this preparation?", isPresented: $confirm, titleVisibility: .visible) { Button("Save preparation") { commitPreparation() }; Button("Cancel", role: .cancel) {} } message: { Text("Insufficient or unknown inventory requires reconciliation. No nutrition is logged until consumption.") }
                .sheet(item: $replacingLine) { line in
                    CookingReplacementSheet(line: line, recipe: recipe) { replacement in
                        if let index = actual.firstIndex(where: { $0.id == replacement.id }) {
                            actual[index] = replacement
                            amounts[replacement.id] = Format.input(replacement.quantity)
                            stockAmounts.removeValue(forKey: replacement.id)
                            checked.remove(replacement.id)
                        }
                    }
                }
        }.onAppear {
            if !initialized {
                initialized = true
                let servings = requestedServings ?? mealID.flatMap { store.meal($0)?.servings } ?? recipe.servings
                let scale = servings / recipe.servings
                actual = recipe.ingredients.map { line in var copy = line; copy.quantity *= scale; return copy }
                for line in actual { amounts[line.id] = Format.input(line.quantity); stockAmounts[line.id] = Format.input(line.stockQuantity) }; portions = Format.input(servings)
                do {
                    batchInputs = try BatchPlanning.uses(for: recipe, servings: servings, mealID: mealID, state: store.state)
                    for (index, use) in batchInputs.enumerated() { inputAmounts[index] = Format.input(use.portions) }
                } catch { store.error = error.localizedDescription }
                for portion in plannedPortions { portionStorage[portion.id] = portion.storage }
            }

            UIApplication.shared.isIdleTimerDisabled = store.state.settings.keepScreenAwake
        }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
    private var actualNutrition: NutritionEstimate? {
        do {
            let lines = try CookingDraft.actualIngredients(lines: actual, amounts: amounts)
            let inputs = try batchInputs.enumerated().map { index, use in
                BatchInputUse(batchID: use.batchID, portions: try Format.decimal(inputAmounts[index] ?? ""))
            }
            return try CookingDraft.nutrition(lines: lines, inputs: inputs, state: store.state)
        } catch { return nil }
    }
    private var stockReview: String {
        do {
            var lines = try CookingDraft.actualIngredients(lines: actual, amounts: amounts)
            for index in lines.indices where lines[index].requiresStockMeasurement == true {
                lines[index].stockQuantity = try Format.decimal(stockAmounts[lines[index].id] ?? "")
            }
            if lines.isEmpty { return "No fresh ingredients to deduct. Review source portions separately." }
            try CookingDraft.checkStock(lines: lines, state: store.state)
            return "Available stock covers the actual fresh ingredients. Source portions are checked when saving."
        } catch { return "Stock review: " + error.localizedDescription }
    }
    private func sourceBatches(for use: BatchInputUse) -> [PreparedBatch] {
        let recipeID = store.batch(use.batchID)?.recipeSnapshot?.id
        let requirementID = store.batch(use.batchID).flatMap { BatchPlanning.requirementID(of: $0, in: store.state) }
        return store.state.batches.filter { batch in
            batch.effectiveStage == .rawMarinated && batch.status == "available" && batch.remainingPortions > 0
                && batch.recipeSnapshot?.id == recipeID
                && (batch.assignedMealID == nil || batch.assignedMealID == mealID)
                && (requirementID == nil || BatchPlanning.requirementID(of: batch, in: store.state) == requirementID)
        }.sorted { ($0.useByDate ?? "9999", $0.id) < ($1.useByDate ?? "9999", $1.id) }
    }
    private func usableLots(for line: RecipeIngredient) -> [InventoryLot] {
        guard let ingredient = store.ingredient(line.ingredientID) else { return [] }
        return store.state.lots.filter { (try? InventoryStock.knownQuantity(of: $0, ingredient: ingredient, unit: line.unit)) != nil }
    }
    private func commitPreparation() {
        let success = store.commit { state in
            var preparedLines = try CookingDraft.actualIngredients(lines: actual, amounts: amounts)
            for index in preparedLines.indices where preparedLines[index].requiresStockMeasurement == true {
                preparedLines[index].stockQuantity = try Format.decimal(stockAmounts[preparedLines[index].id] ?? "")
            }
            let actualInputs = try batchInputs.enumerated().map { index, use in BatchInputUse(batchID: use.batchID, portions: try Format.decimal(inputAmounts[index] ?? "")) }
            let records = try plannedPortions.map { portion in BatchPortionRecord(id: portion.id, measuredWeightGrams: try Format.optional(portionWeights[portion.id] ?? ""), storage: try Format.nonempty(portionStorage[portion.id] ?? portion.storage, field: "Portion storage")) }
            let count = try Format.decimal(portions); let weight = try Format.optional(yield)
            let linkedTaskID = CookingDraft.preparationTaskID(explicit: preparationTaskID, requirementID: requirementID, mealID: mealID, state: state)
            let batch = PreparedBatch(id: batchID, name: recipe.name, recipeSnapshot: recipe, actualIngredients: preparedLines, originalPortions: count, remainingPortions: count, preparedQuantity: weight, remainingQuantity: weight, nutrition: try NutritionEngine.estimate(preparedLines, ingredients: state.ingredients), storage: try Format.nonempty(storage, field: "Storage"), useByDate: useBy.isEmpty ? nil : useBy, imageID: recipe.imageID, mealID: mealID, requirementID: requirementID, stage: recipe.stage, batchInputs: actualInputs.isEmpty ? nil : actualInputs, portionRecords: records.isEmpty ? nil : records, preparationTaskID: linkedTaskID)
            try InventoryEngine.prepare(state: &state, batch: batch, operationID: operationID)
        }
        if success { prepared = true; UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

private struct CookingReplacementSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let line: RecipeIngredient
    let recipe: Recipe
    let onReplace: (RecipeIngredient) -> Void
    @State private var ingredientID = ""
    @State private var quantity = ""
    @State private var unit: MeasureUnit = .g
    @State private var error: String?
    private var choices: [IngredientDefinition] {
        store.state.ingredients.filter { ingredient in
            !ingredient.archived && ingredient.id != line.ingredientID && store.state.lots.contains { $0.ingredientID == ingredient.id && InventoryStock.hasStock($0) }
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Replace \(store.ingredient(line.ingredientID)?.name ?? line.ingredientID) for this preparation only. Enter the actual replacement quantity; quantities are not transferred between ingredients.").font(.footnote)
                    Picker("Replacement ingredient", selection: $ingredientID) {
                        Text("Choose from pantry").tag("")
                        ForEach(choices) { ingredient in Text(ingredient.name).tag(ingredient.id) }
                    }.accessibilityIdentifier("cooking-replacement-ingredient")
                    if choices.isEmpty { Text("Add an ingredient with stock in Pantry before replacing.").foregroundStyle(.secondary) }
                    if let ingredient = store.ingredient(ingredientID) {
                        Text(Format.stockSummary(InventoryStock.summary(for: ingredient, lots: store.state.lots, unit: unit))).font(.caption)
                        TextField("Actual replacement quantity", text: $quantity).keyboardType(.decimalPad).accessibilityIdentifier("cooking-replacement-quantity")
                        Picker("Replacement unit", selection: $unit) { ForEach(MeasureUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) } }.accessibilityIdentifier("cooking-replacement-unit")
                    }
                    if let error { Text(error).foregroundStyle(.red) }
                }
            }.keyboardDismissal().navigationTitle("Replace ingredient")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("cooking-replacement-cancel") }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Use replacement") {
                            do {
                                guard let ingredient = choices.first(where: { $0.id == ingredientID }) else { throw DomainError("Choose a replacement ingredient.") }
                                let replacement = try CookingDraft.replacement(line: line, with: ingredient, quantity: quantity, unit: unit, recipe: recipe)
                                onReplace(replacement); dismiss()
                            } catch { self.error = error.localizedDescription }
                        }.disabled(ingredientID.isEmpty || quantity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("cooking-replacement-save")
                    }
                }
                .onChange(of: ingredientID) { _, selected in
                    unit = store.ingredient(selected)?.defaultUnit ?? .g
                    quantity = ""; error = nil
                }
        }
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
                            Text(timer.remaining(at: context.date) <= 0 ? "Finished" : "\(Format.duration(Int(timer.remaining(at: context.date).rounded(.up))))\(timer.deadline == nil ? " · paused" : "")").font(.title2.monospacedDigit())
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
    static func nutrition(lines: [RecipeIngredient], inputs: [BatchInputUse], state: StoreState) throws -> NutritionEstimate {
        var estimates: [NutritionEstimate] = []
        if !lines.isEmpty { estimates.append(try NutritionEngine.estimate(lines, ingredients: state.ingredients)) }
        for input in inputs {
            guard let source = state.batches.first(where: { $0.id == input.batchID }) else { throw DomainError("Choose an available source portion.") }
            guard input.portions > 0, source.originalPortions > 0 else { throw DomainError("Source portions and original portions must be positive.") }
            estimates.append(NutritionEngine.scale(source.nutrition, numerator: input.portions, denominator: source.originalPortions))
        }
        return NutritionEngine.combine(estimates)
    }

    /// Exercise the same FEFO/manual-lot allocation as preparation on an unpublished copy.
    static func checkStock(lines: [RecipeIngredient], state: StoreState) throws {
        var preview = state
        let batch = PreparedBatch(name: "Stock review", actualIngredients: lines)
        try InventoryEngine.prepare(state: &preview, batch: batch, operationID: UUID().uuidString)
    }

    static func canReplace(line: RecipeIngredient, recipe: Recipe) -> Bool {
        guard recipe.stage == .rawMarinated, let proteinID = recipe.rawProteinIngredientID else { return true }
        return line.ingredientID != proteinID && recipe.ingredients.first(where: { $0.id == line.id })?.ingredientID != proteinID
    }

    static func replacement(line: RecipeIngredient, with ingredient: IngredientDefinition, quantity: String, unit: MeasureUnit, recipe: Recipe) throws -> RecipeIngredient {
        guard canReplace(line: line, recipe: recipe) else { throw DomainError("The raw protein is linked to named marinade portions. Prepare a separate recipe to use another protein.") }
        guard ingredient.id != line.ingredientID, !ingredient.archived else { throw DomainError("Choose a different active ingredient.") }
        return RecipeIngredient(id: line.id, ingredientID: ingredient.id, quantity: try Format.decimal(quantity), unit: unit, basis: ingredient.basis, optional: line.optional)
    }

    static func preparationTaskID(explicit: String?, requirementID: String?, mealID: String?, state: StoreState) -> String? {
        if let explicit { return explicit }
        let requirementTaskID = state.batchRequirements.first { $0.id == requirementID }?.preparationTaskID
        return state.tasks.first { task in
            !task.completed && !task.kind.localizedCaseInsensitiveContains("defrost") &&
            (task.id == requirementTaskID || (requirementID != nil && task.batchRequirementID == requirementID) || (mealID != nil && task.mealID == mealID))
        }?.id
    }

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
            Section("Raw marinated - cook before eating") { ForEach(store.state.batches.filter { $0.effectiveStage == .rawMarinated }) { batch in batchRow(batch) } }
            Section("Ready to eat") { ForEach(store.state.batches.filter { $0.effectiveStage == .readyToEat }) { batch in batchRow(batch) } }
        }.navigationTitle("Prepared food")
    }
    private func batchRow(_ batch: PreparedBatch) -> some View {
        NavigationLink { BatchDetail(id: batch.id) } label: { VStack(alignment: .leading) { Text(batch.name); Text("\(Format.number(batch.remainingPortions)) portions · \(batch.storage)").font(.caption).foregroundStyle(.secondary); if let date = batch.useByDate { Text("Use by \(date)").font(.caption) } } }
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
    @State private var consumedDate = Date.now
    @State private var transferID = UUID().uuidString
    @State private var defrostID = UUID().uuidString
    @State private var consuming = false
    @State private var wasting = false
    @State private var creatingContainer = false
    var body: some View {
        if let batch = store.batch(id) {
            Form {
                Section("Remaining") {
                    LabeledContent("Stage", value: batch.effectiveStage == .rawMarinated ? "Raw marinated · cook before eating" : "Ready to eat")
                    if let portion = batch.portionID { LabeledContent("Portion", value: portion) }
                    if let raw = batch.rawProteinGrams { LabeledContent("Original raw protein for this portion", value: "\(Format.input(raw)) g, excluding marinade") }
                    LabeledContent("Portions", value: Format.number(batch.remainingPortions))
                        .accessibilityElement(children: .ignore).accessibilityLabel("Remaining portions").accessibilityValue(Format.number(batch.remainingPortions)).accessibilityIdentifier("batch-remaining-portions")
                    if let weight = batch.remainingQuantity { LabeledContent("Weight", value: "\(Format.number(weight)) \(batch.unit.rawValue)") }
                    LabeledContent("Storage", value: batch.storage); LabeledContent("Use by", value: batch.useByDate ?? "Not set"); NutritionSummary(nutrition: batch.nutrition); Text("Nutrition above describes the original complete batch.").font(.caption)
                }
                let children = store.state.batches.filter { $0.parentBatchID == batch.id }
                if !children.isEmpty { Section("Portions & actual storage") { ForEach(children) { child in NavigationLink { BatchDetail(id: child.id) } label: { VStack(alignment: .leading) { Text(child.name); Text("\(Format.number(child.remainingPortions)) portions - \(child.storage)").font(.caption).foregroundStyle(.secondary) } } } } }
                if let parent = batch.parentBatchID { Section { NavigationLink("Original preparation") { BatchDetail(id: parent) } } }
                if !(batch.batchInputs ?? []).isEmpty { Section("Raw portions cooked") { ForEach(batch.batchInputs ?? []) { input in NavigationLink { BatchDetail(id: input.batchID) } label: { Text("\(Format.input(input.portions)) portions - \(store.batch(input.batchID)?.name ?? input.batchID)") } } } }
                Section("Actual ingredients used") {
                    ForEach(batch.actualIngredients) { line in LabeledContent(store.ingredient(line.ingredientID)?.name ?? line.ingredientID, value: "\(Format.number(line.quantity)) \(line.unit.rawValue) · \(line.basis.rawValue)") }
                    if let recipe = batch.recipeSnapshot { NavigationLink("Recipe saved with this batch") { RecipeDetail(id: recipe.id, snapshot: recipe, savedNutrition: batch.nutrition, savedServings: batch.originalPortions) } }
                }
                if batch.effectiveStage == .readyToEat { Section("Log consumption") {
                    if batch.preparedQuantity != nil { Toggle("Measure by weight", isOn: $byWeight) }
                    Picker("Destination meal", selection: $selectedMeal) {
                        Text("Unplanned consumption").tag("")
                        ForEach(store.state.meals.filter { $0.recipeID == batch.recipeSnapshot?.id && $0.status != .skipped }) { meal in Text("\(meal.date) \(meal.time) · \(meal.name)\(meal.status == .consumed ? " · completed" : "")").tag(meal.id) }
                    }
                    DatePicker("Date eaten", selection: $consumedDate, displayedComponents: .date).accessibilityIdentifier("batch-consumed-date")
                    if let meal = store.meal(selectedMeal) {
                        Button("Use planned meal date (\(meal.date))") {
                            if let value = try? DateRules.instant(date: meal.date, time: "12:00", timeZone: store.state.settings.timeZone) { consumedDate = value }
                        }.accessibilityIdentifier("use-planned-consumption-date")
                    }
                    Text("Counts toward \(Format.date(consumedDate, zone: store.state.settings.timeZone)). Choose the day you ate it, even when logging later.").font(.caption).foregroundStyle(.secondary)
                    NumericField(title: byWeight ? "Consumed \(batch.unit.rawValue)" : "Consumed portions", text: $amount)
                    Button("Log consumed food", systemImage: "fork.knife") { consuming = true }.disabled(batch.remainingPortions <= 0)
                }
                }
                Section("Waste / shared food") { NumericField(title: byWeight ? "Quantity in \(batch.unit.rawValue)" : "Portions", text: $wasted); Toggle("Spoiled food", isOn: $spoiled); Button(spoiled ? "Record spoilage" : "Record waste / food given away", role: .destructive) { wasting = true }; Text("Food removed here does not count as consumed nutrition.").font(.caption).foregroundStyle(.secondary) }
                Section("Storage") {
                    Button("Separate into named container", systemImage: "shippingbox") { creatingContainer = true }.disabled(batch.remainingPortions <= 0 || batch.status != "available" || (batch.effectiveStage == .rawMarinated && batch.portionID != nil))
                    if batch.effectiveStage == .rawMarinated && batch.portionID != nil { Text("This named raw portion keeps its planned identity. Use an actual partial cooking amount when preparing a meal instead.").font(.footnote).foregroundStyle(.secondary) }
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
                        let day = Format.date(consumedDate, zone: state.settings.timeZone)
                        if byWeight { try InventoryEngine.consumeWeight(state: &state, batchID: id, quantity: Format.decimal(amount), operationID: consumeID, mealID: selectedMeal.isEmpty ? nil : selectedMeal, consumedDate: day, consumedTimeZone: state.settings.timeZone) } else { try InventoryEngine.consume(state: &state, batchID: id, portions: Format.decimal(amount), mealID: selectedMeal.isEmpty ? nil : selectedMeal, operationID: consumeID, consumedDate: day, consumedTimeZone: state.settings.timeZone) } }) { consumeID = UUID().uuidString; amount = "" }
                } }
                .onAppear { if let mealID = batch.mealID, store.meal(mealID)?.status != .consumed { selectedMeal = mealID } }
                .environment(\.timeZone, TimeZone(identifier: store.state.settings.timeZone) ?? .current)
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
