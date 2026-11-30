import SwiftUI
import OpenMealCore

struct PreparationTaskRow: View {
    let task: PreparationTask
    var body: some View {
        NavigationLink { PreparationTaskDetail(id: task.id) } label: {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                    Text("\(task.date) · \(task.time) · \(task.completed ? "Completed" : "Pending")").font(.caption).foregroundStyle(.secondary)
                }
            } icon: { Image(systemName: task.completed ? "checkmark.circle.fill" : "circle") }
        }.accessibilityElement(children: .combine).accessibilityIdentifier("preparation-task-" + task.id)
    }
}

struct PreparationTaskDetail: View {
    @Environment(AppStore.self) private var store
    let id: String
    @State private var cooking = false
    @State private var confirming = false
    @State private var operationID = UUID().uuidString
    private var task: PreparationTask? { store.state.tasks.first { $0.id == id } }
    private var requirement: BatchRequirement? {
        guard let task else { return nil }
        return task.batchRequirementID.flatMap { id in store.state.batchRequirements.first { $0.id == id } }
            ?? store.state.batchRequirements.first { $0.preparationTaskID == task.id }
    }
    private var recipe: Recipe? {
        guard let task else { return nil }
        return (requirement?.recipeID ?? task.recipeID ?? task.mealID.flatMap { store.meal($0)?.recipeID }).flatMap { store.recipe($0) }
            ?? task.batchID.flatMap { store.batch($0)?.recipeSnapshot }
    }
    private var servings: Decimal { requirement?.servings ?? task?.mealID.flatMap { store.meal($0)?.servings } ?? recipe?.servings ?? 1 }
    private var portions: [PreparedBatch] {
        guard let task else { return [] }
        return store.state.batches.filter { batch in
            if let portionID = task.portionID { return batch.portionID == portionID }
            return batch.id == task.batchID
        }
    }
    private var rawStockGroups: [PreparationStockLocation] {
        guard let task, let recipe else { return [] }
        return PreparationStockLocation.groups(task: task, recipe: recipe, servings: servings, state: store.state)
    }
    private var transfersPreparedPortion: Bool { task?.portionID != nil || task?.batchID != nil }
    private var defrost: Bool { task?.kind.localizedCaseInsensitiveContains("defrost") == true }
    var body: some View {
        if let task {
            List {
                Section("Task") {
                    Text(task.title).font(.title2)
                    LabeledContent("Scheduled", value: "\(task.date) · \(task.time) · \(task.timeZone)")
                    LabeledContent("Status", value: task.completed ? "Completed" : "Pending").accessibilityIdentifier("preparation-task-status")
                    if let notes = task.notes, !notes.isEmpty {
                        if requirement?.preparationTaskID == task.id && task.batchRequirementID == nil {
                            DisclosureGroup("Historical task notes") { Text(notes); Text("These notes were retained from the earlier task. Use the linked recipe and exact scaled ingredients below for this preparation.").font(.caption).foregroundStyle(.secondary) }
                        } else { Text(notes) }
                    }
                }
                if defrost {
                    Section(transfersPreparedPortion ? "Portion transfer" : "Raw stock & physical task") {
                        if let portionID = task.portionID { LabeledContent("Portion", value: portionID) }
                        if let quantity = task.quantity { LabeledContent("Planned quantity", value: "\(Format.input(quantity)) \(task.unit?.rawValue ?? "portions")") }
                        if let from = task.fromStorage { LabeledContent("Planned source", value: from) }
                        LabeledContent("Destination", value: task.toStorage ?? "Refrigerator")
                        ForEach(portions) { batch in
                            Text(batch.name).font(.headline)
                            LabeledContent("Actual current storage", value: batch.storage)
                            LabeledContent("Available", value: "\(Format.input(batch.remainingPortions)) portions")
                            if let weight = batch.remainingQuantity { LabeledContent("Measured weight", value: "\(Format.input(weight)) \(batch.unit.rawValue)") }
                            if let raw = batch.rawProteinGrams { LabeledContent("Original raw protein", value: "\(Format.input(raw)) g") }
                            if let meal = batch.assignedMealID.flatMap({ store.meal($0) }) { Text("For \(meal.date) \(meal.time) · \(meal.name)") }
                            NavigationLink("View actual portion") { BatchDetail(id: batch.id) }
                        }
                        if transfersPreparedPortion {
                            if portions.isEmpty { Text("This portion has not been prepared yet. Complete its preparation before transferring it.").foregroundStyle(.secondary) }
                            Text("Completion moves the actual stock to the destination. It does not log eating.").font(.footnote).foregroundStyle(.secondary)
                        } else {
                            ForEach(rawStockGroups) { group in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(group.ingredient.name).font(.headline)
                                    LabeledContent("Actual recorded storage", value: group.storage)
                                    Text(Format.stockSummary(InventoryStock.summary(for: group.ingredient, lots: group.lots)))
                                    ForEach(group.lots) { lot in
                                        NavigationLink { LotDetail(id: lot.id) } label: {
                                            Text("\(Format.lotQuantity(lot)) - \(lot.storage)").font(.caption)
                                        }
                                    }
                                }
                            }
                            if rawStockGroups.isEmpty { Text("No available raw stock is recorded for the linked recipe.").foregroundStyle(.secondary) }
                            Text("Completion records this physical task only; it does not deduct stock or move the entire lot. For part of a lot, record actual storage separately.").font(.footnote).foregroundStyle(.secondary)
                            Text("If the selected portion is frozen, defrost it safely in the refrigerator. Check its actual condition first; the recorded location above may already be Fridge. Freeze later-week portions promptly as appropriate for the ingredient.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                if let recipe {
                    Section("Recipe & duration") {
                        NavigationLink(recipe.name) { RecipeDetail(id: recipe.id) }
                        LabeledContent("Prepare", value: "\(Format.input(servings)) servings")
                        Text("Prep \(recipe.prepMinutes) min · Cook \(recipe.cookMinutes) min · Marinate \(recipe.marinateMinutes) min")
                        if !recipe.equipment.isEmpty { Text("Equipment: " + recipe.equipment.joined(separator: ", ")) }
                    }
                    Section("Exact scaled ingredients") {
                        ForEach(recipe.ingredients) { line in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(store.ingredient(line.ingredientID)?.name ?? line.ingredientID)
                                Text("\(Format.input(line.quantity * servings / recipe.servings)) \(line.unit.rawValue)").font(.subheadline)
                                if let ingredient = store.ingredient(line.ingredientID) { Text(Format.stockSummary(InventoryStock.summary(for: ingredient, lots: store.state.lots))).font(.caption).foregroundStyle(.secondary) }
                                if let preparation = line.preparation { Text(preparation).font(.caption) }
                            }
                        }
                        ForEach(recipe.batchInputs ?? []) { input in Text("\(Format.input(input.portions * servings / recipe.servings)) portions · \(store.recipe(input.recipeID)?.name ?? input.recipeID)") }
                    }
                    Section("Instructions") {
                        ForEach(Array(recipe.steps.enumerated()), id: \.element.id) { index, step in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(index + 1). \(step.text)")
                                if let seconds = step.timerSeconds { Text(Format.duration(seconds)).font(.caption) }
                                if let temperature = step.temperatureC { Text("\(Format.number(temperature)) °C").font(.caption) }
                            }
                        }
                    }
                    if let storage = recipe.storageGuidance { Section("Storage guidance") { Text(storage) } }
                    if let safety = recipe.safety { Section("Food safety") { Text(safety) } }
                }
                let future = store.state.meals.filter { meal in requirement?.mealIDs.contains(meal.id) == true || meal.id == task.mealID }.sorted { ($0.date, $0.time, $0.id) < ($1.date, $1.time, $1.id) }
                if !future.isEmpty { Section("Meals using this preparation") { ForEach(future) { meal in NavigationLink { MealDetail(id: meal.id) } label: { MealRow(meal: meal) } } } }
                Section {
                    if task.completed {
                        Button("Undo completion", systemImage: "arrow.uturn.backward") { confirming = true }.accessibilityIdentifier("preparation-task-undo")
                        if task.completionOperationID == nil { Text("This older completion has no preparation record. Undo changes its status only.").font(.footnote).foregroundStyle(.secondary) }
                    } else if !defrost, recipe != nil {
                        Button("Review actual preparation", systemImage: "frying.pan") { cooking = true }.accessibilityIdentifier("preparation-task-prepare")
                        Text("Review ingredients and portions, then save preparation to complete this task.").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Button(defrost && transfersPreparedPortion ? "Complete transfer" : "Complete task", systemImage: "checkmark.circle") { confirming = true }.accessibilityIdentifier("preparation-task-complete")
                    }
                }
            }.navigationTitle("Preparation task")
                .fullScreenCover(isPresented: $cooking) {
                    if let recipe { CookingView(recipe: recipe, mealID: task.mealID, requestedServings: servings, requirementID: requirement?.id, preparationTaskID: task.id) }
                }
                .confirmationDialog(task.completed ? "Undo this completion?" : (defrost && transfersPreparedPortion ? "Transfer this actual portion?" : "Complete this task?"), isPresented: $confirming, titleVisibility: .visible) {
                    Button(task.completed ? "Confirm undo" : "Confirm completion") {
                        if store.commit({ state in
                            if task.completed { try PreparationTasks.undo(state: &state, taskID: id, reversalID: operationID) }
                            else { try PreparationTasks.complete(state: &state, taskID: id, operationID: operationID) }
                        }) { operationID = UUID().uuidString }
                    }
                    Button("Cancel", role: .cancel) {}
                }
        } else { ContentUnavailableView("Task unavailable", systemImage: "checklist") }
    }
}

/// Read-only actual stock grouped by recorded location; no physical transfer is inferred.
struct PreparationStockLocation: Identifiable {
    let ingredient: IngredientDefinition
    let storage: String
    let lots: [InventoryLot]
    var id: String { ingredient.id + ":" + storage }
    static func groups(task: PreparationTask, recipe: Recipe, servings: Decimal, state: StoreState) -> [Self] {
        let matching = recipe.ingredients.filter { line in
            guard let quantity = task.quantity, let unit = task.unit,
                  let ingredient = state.ingredients.first(where: { $0.id == line.ingredientID }),
                  let amount = try? UnitConverter.convert(quantity, from: unit, to: line.unit, ingredient: ingredient) else { return false }
            return line.quantity * servings / recipe.servings == amount
        }
        let lines = matching.isEmpty ? recipe.ingredients : matching
        let ids = Set(lines.map(\.ingredientID))
        return state.ingredients.filter { ids.contains($0.id) }.flatMap { ingredient in
            let lots = state.lots.filter { $0.ingredientID == ingredient.id && InventoryStock.hasStock($0) }
            return Dictionary(grouping: lots, by: \.storage).keys.sorted().map { storage in
                Self(ingredient: ingredient, storage: storage, lots: lots.filter { $0.storage == storage }.sorted { $0.id < $1.id })
            }
        }.sorted { ($0.ingredient.name, $0.storage) < ($1.ingredient.name, $1.storage) }
    }
}
