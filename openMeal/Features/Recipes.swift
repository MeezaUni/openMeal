import SwiftUI
import OpenMealCore

struct RecipeList: View {
    @Environment(AppStore.self) private var store
    @State private var add = false
    @State private var search = ""
    @State private var showArchived = false
    @State private var favoritesOnly = false
    private var recipes: [Recipe] {
        store.state.recipes.filter { recipe in
            (showArchived || !recipe.archived) && (!favoritesOnly || recipe.favorite) && (search.isEmpty || ([recipe.name, recipe.cuisine, recipe.category] + recipe.tags).contains { $0.localizedCaseInsensitiveContains(search) })
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    var body: some View {
        List {
            ForEach(recipes) { recipe in NavigationLink { RecipeDetail(id: recipe.id) } label: {
                HStack { FoodImage(imageID: recipe.imageID, symbol: "fork.knife").frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 8)); VStack(alignment: .leading) { Text(recipe.name); Text("\(recipe.prepMinutes + recipe.cookMinutes) min · \(Format.number(recipe.servings)) servings").font(.caption).foregroundStyle(.secondary) }; if recipe.favorite { Image(systemName: "star.fill").foregroundStyle(.secondary).accessibilityLabel("Favorite") } }
            } }
            if store.state.recipes.isEmpty { ContentUnavailableView("No recipes yet", systemImage: "book.closed", description: Text("Create a recipe from your ingredient catalogue.")) }
            else if recipes.isEmpty { Text("No recipes match these filters.").foregroundStyle(.secondary) }
        }.navigationTitle("Recipes").searchable(text: $search).toolbar { Menu { Toggle("Include archived", isOn: $showArchived); Toggle("Favorites only", isOn: $favoritesOnly) } label: { Label("Filter recipes", systemImage: "line.3.horizontal.decrease") }; Button("Add recipe", systemImage: "plus") { add = true } }.sheet(isPresented: $add) { RecipeEditor(recipe: .init(name: "")) }
    }
}

struct RecipeDetail: View {
    @Environment(AppStore.self) private var store
    let id: String
    var snapshot: Recipe? = nil
    var savedNutrition: NutritionEstimate? = nil
    var savedServings: Decimal? = nil
    @State private var edit = false
    @State private var cook = false
    @State private var schedule = false
    var body: some View {
        if let recipe = snapshot ?? store.recipe(id) {
            List {
                if snapshot != nil { Section { Text("Recipe saved with this preparation · revision \(recipe.revision)").font(.caption).foregroundStyle(.secondary); if store.recipe(id) != nil { NavigationLink("View current recipe") { RecipeDetail(id: id) } } } }
                if snapshot == nil {
                    Section {
                        Button("Start cooking", systemImage: "frying.pan") { cook = true }
                            .buttonStyle(.borderedProminent).frame(minHeight: 44).accessibilityIdentifier("recipe-start-cooking")
                        Text("Change ingredients and amounts on the cooking screen.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if recipe.imageID != nil { FoodImage(imageID: recipe.imageID, symbol: "fork.knife").frame(maxWidth: .infinity).frame(height: 140).listRowBackground(Color.clear) }
                if !recipe.description.isEmpty { Text(recipe.description) }
                Section(snapshot == nil ? "Nutrition per serving" : "Nutrition from this cook") {
                    if let estimate = snapshot == nil ? try? NutritionEngine.estimate(recipe: recipe, recipes: store.state.recipes, ingredients: store.state.ingredients) : savedNutrition {
                        MealNutritionLine(estimate: NutritionEngine.scale(estimate, numerator: 1, denominator: savedServings ?? recipe.servings))
                        DisclosureGroup("Full nutrition and recipe details") {
                            NutritionSummary(nutrition: estimate, context: "Whole recipe")
                            LabeledContent("Makes", value: "\(Format.number(savedServings ?? recipe.servings)) servings")
                            Text("Prep \(recipe.prepMinutes) min · Cook \(recipe.cookMinutes) min")
                            if recipe.marinateMinutes > 0 { Text("Marinate \(recipe.marinateMinutes) min") }
                            if recipe.stage == .rawMarinated { Text("Raw marinated food. Cook before eating.") }
                        }
                    } else { Text("Nutrition has not been recorded yet.").foregroundStyle(.secondary) }
                    if !recipe.equipment.isEmpty { Label(recipe.equipment.joined(separator: ", "), systemImage: "frying.pan") }
                }
                Section("Ingredients") { ForEach(recipe.ingredients) { line in VStack(alignment: .leading) { Text(store.ingredient(line.ingredientID)?.name ?? line.ingredientID); Text("\(Format.number(line.quantity)) \(line.unit.rawValue) · \(line.basis.rawValue)\(line.optional ? " · optional" : "")").foregroundStyle(.secondary).font(.subheadline); if let prep = line.preparation { Text(prep).font(.caption) } } } }
                if !(recipe.batchInputs ?? []).isEmpty { Section("Prepared ingredients") { ForEach(recipe.batchInputs ?? []) { input in NavigationLink { RecipeDetail(id: input.recipeID) } label: { Text("\(Format.input(input.portions)) portions - \(store.recipe(input.recipeID)?.name ?? input.recipeID)") } } } }
                Section("Instructions") { ForEach(Array(recipe.steps.enumerated()), id: \.element.id) { index, step in VStack(alignment: .leading, spacing: 6) { Text("\(index + 1). \(step.text)"); if let temperature = step.temperatureC { Text("\(Format.number(temperature)) °C").font(.caption) }; if let seconds = step.timerSeconds { Text("Timer: \(Format.duration(seconds))").font(.caption) } } } }
                if let safety = recipe.safety { Section("Food safety") { Text(safety) } }
                if let guidance = recipe.storageGuidance { Section("Storage") { Text(guidance) } }
                if snapshot == nil { Section { Button("Schedule meal", systemImage: "calendar.badge.plus") { schedule = true }; Button(recipe.favorite ? "Remove favorite" : "Favorite", systemImage: "star") { store.commit { state in if let i = state.recipes.firstIndex(where: { $0.id == id }) { state.recipes[i].favorite.toggle() } } }; Button("Duplicate", systemImage: "doc.on.doc") { store.commit { state in var copy = recipe; copy.id = UUID().uuidString; copy.revision = 1; copy.name += " copy"; state.recipes.append(copy) } } } }
            }.navigationTitle(recipe.name).toolbar { if snapshot == nil { Button("Edit") { edit = true } } }
                .sheet(isPresented: $edit) { RecipeEditor(recipe: recipe) }
                .sheet(isPresented: $schedule) { MealEditor(recipeID: id) }
                .fullScreenCover(isPresented: $cook) { CookingView(recipe: recipe, mealID: nil) }
        }
    }
}

struct RecipeEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var recipe: Recipe
    @State private var servings = ""
    @State private var yieldAmount = ""
    @State private var yieldUnit = MeasureUnit.g
    @State private var initialized = false
    @State private var addIngredient = false
    @State private var addStep = false
    @State private var editingLine: RecipeIngredient?
    @State private var editingStep: RecipeStep?
    var body: some View {
        SheetFrame(title: "Recipe", save: save) {
            Form {
                Section("Recipe") { TextField("Name", text: $recipe.name); TextField("Description", text: $recipe.description, axis: .vertical); PhotoField(imageID: $recipe.imageID, symbol: "fork.knife"); NumericField(title: "Servings", text: $servings); TextField("Category", text: $recipe.category); TextField("Cuisine", text: $recipe.cuisine); Stepper("Prep: \(recipe.prepMinutes) min", value: $recipe.prepMinutes, in: 0...1440); Stepper("Cook: \(recipe.cookMinutes) min", value: $recipe.cookMinutes, in: 0...1440); Stepper("Marinate: \(recipe.marinateMinutes) min", value: $recipe.marinateMinutes, in: 0...10080) }
                Section("Ingredients") { ForEach(recipe.ingredients) { line in Button { editingLine = line } label: { Text("\(store.ingredient(line.ingredientID)?.name ?? line.ingredientID) · \(Format.number(line.quantity)) \(line.unit.rawValue)") }.tint(.primary) }.onDelete { recipe.ingredients.remove(atOffsets: $0) }; Button("Add ingredient") { addIngredient = true }; Text("Historical preparations retain their original recipe.").font(.caption).foregroundStyle(.secondary) }
                Section("Ordered instructions") { ForEach(recipe.steps) { step in Button { editingStep = step } label: { Text(step.text) }.tint(.primary) }.onDelete { recipe.steps.remove(atOffsets: $0) }.onMove { recipe.steps.move(fromOffsets: $0, toOffset: $1) }; Button("Add step") { addStep = true } }
                Section("Reference yield") { NumericField(title: "Yield quantity (optional)", text: $yieldAmount); Picker("Yield unit", selection: $yieldUnit) { ForEach(MeasureUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) } }; Text("A recipe reference only. Record the actual measured yield after cooking.").font(.caption).foregroundStyle(.secondary) }
                Section("Guidance") { TextField("Storage guidance", text: Binding($recipe.storageGuidance, replacingNilWith: ""), axis: .vertical); TextField("Food safety", text: Binding($recipe.safety, replacingNilWith: ""), axis: .vertical); TextField("Source", text: Binding($recipe.source, replacingNilWith: "")); TextField("Notes", text: Binding($recipe.notes, replacingNilWith: ""), axis: .vertical); Toggle("Archived", isOn: $recipe.archived) }
                Section("Equipment & variations") {
                    TextField("Equipment, comma separated", text: Binding(get: { recipe.equipment.joined(separator: ", ") }, set: { recipe.equipment = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }))
                    TextField("Tags, comma separated", text: Binding(get: { recipe.tags.joined(separator: ", ") }, set: { recipe.tags = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }))
                    TextField("Substitution guidance, one per line", text: Binding(get: { recipe.substitutions.joined(separator: "\n") }, set: { recipe.substitutions = $0.split(separator: "\n").map(String.init) }), axis: .vertical)
                }
            }.toolbar { EditButton() }
        }.onAppear { if !initialized { initialized = true; servings = Format.input(recipe.servings); yieldAmount = Format.input(recipe.yieldQuantity); yieldUnit = recipe.yieldUnit ?? .g } }
            .sheet(isPresented: $addIngredient) { RecipeLineEditor { recipe.ingredients.append($0) } }
            .sheet(item: $editingLine) { line in RecipeLineEditor(existing: line) { replacement in if let index = recipe.ingredients.firstIndex(where: { $0.id == line.id }) { recipe.ingredients[index] = replacement } } }
            .sheet(isPresented: $addStep) { StepEditor { recipe.steps.append($0) } }
            .sheet(item: $editingStep) { step in StepEditor(existing: step) { replacement in if let index = recipe.steps.firstIndex(where: { $0.id == step.id }) { recipe.steps[index] = replacement } } }
    }
    private func save() {
        if store.commit({ state in
            recipe.name = try Format.nonempty(recipe.name, field: "Name"); recipe.servings = try Format.decimal(servings)
            recipe.yieldQuantity = try Format.optional(yieldAmount); recipe.yieldUnit = recipe.yieldQuantity == nil ? nil : yieldUnit
            guard !recipe.ingredients.isEmpty || !(recipe.batchInputs ?? []).isEmpty else { throw DomainError("Add at least one ingredient.") }
            if let i = state.recipes.firstIndex(where: { $0.id == recipe.id }) { recipe.revision = state.recipes[i].revision + 1; state.recipes[i] = recipe } else { state.recipes.append(recipe) }
        }) { dismiss() }
    }
}

struct RecipeLineEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var existing: RecipeIngredient? = nil
    var saveLine: (RecipeIngredient) -> Void
    @State private var ingredientID = ""
    @State private var quantity = ""
    @State private var preparation = ""
    @State private var unit = MeasureUnit.g
    @State private var basis = NutritionBasis.raw
    @State private var optional = false
    @State private var initialized = false
    var body: some View {
        SheetFrame(title: "Recipe ingredient", save: {
            do {
                let line = try RecipeLineDraft.make(existing: existing, ingredientID: ingredientID, quantity: quantity, unit: unit, basis: basis, optional: optional, preparation: preparation)
                saveLine(line); dismiss()
            } catch { store.error = error.localizedDescription }
        }) {
            Form { Picker("Ingredient", selection: $ingredientID) { Text("Choose ingredient").tag(""); ForEach(store.state.ingredients.filter { !$0.archived }) { Text($0.name).tag($0.id) } }; NumericField(title: "Quantity", text: $quantity); UnitPicker(unit: $unit); Picker("Basis", selection: $basis) { ForEach(NutritionBasis.allCases, id: \.self) { Text($0.rawValue).tag($0) } }; Toggle("Optional", isOn: $optional); TextField("Preparation instructions", text: $preparation) }
        }.onChange(of: ingredientID) { old, id in if (existing == nil || !old.isEmpty), old != id, let item = store.ingredient(id) { unit = item.defaultUnit; basis = item.basis } }
            .onAppear { guard !initialized else { return }; initialized = true; if let existing { ingredientID = existing.ingredientID; quantity = Format.input(existing.quantity); preparation = existing.preparation ?? ""; unit = existing.unit; basis = existing.basis; optional = existing.optional } }
    }
}
enum RecipeLineDraft {
    static func make(existing: RecipeIngredient?, ingredientID: String, quantity: String, unit: MeasureUnit, basis: NutritionBasis, optional: Bool, preparation: String) throws -> RecipeIngredient {
        guard !ingredientID.isEmpty else { throw DomainError("Choose an ingredient.") }
        let sameIngredient = existing?.ingredientID == ingredientID
        return RecipeIngredient(id: existing?.id ?? UUID().uuidString, ingredientID: ingredientID, quantity: try Format.decimal(quantity), unit: unit, basis: basis, optional: optional, preparation: preparation, lotID: sameIngredient ? existing?.lotID : nil, nutritionReference: sameIngredient ? existing?.nutritionReference : nil, requiresStockMeasurement: sameIngredient ? existing?.requiresStockMeasurement : nil, stockQuantity: sameIngredient ? existing?.stockQuantity : nil)
    }
}

struct StepEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var existing: RecipeStep? = nil
    var saveStep: (RecipeStep) -> Void
    @State private var text = ""
    @State private var temperature = ""
    @State private var seconds = ""
    @State private var initialized = false
    var body: some View { SheetFrame(title: "Cooking step", save: { do { let instruction = try Format.nonempty(text, field: "Instruction"); let timer: Int?; if seconds.isEmpty { timer = nil } else { guard let value = Int(seconds), value > 0 && value <= 604800 else { throw DomainError("Timer must be 1–604800 seconds.") }; timer = value }; saveStep(try .init(id: existing?.id ?? UUID().uuidString, text: instruction, timerSeconds: timer, temperatureC: Format.optional(temperature))); dismiss() } catch { store.error = error.localizedDescription } }) { Form { TextField("Instruction", text: $text, axis: .vertical); NumericField(title: "Timer seconds (optional)", text: $seconds); NumericField(title: "Temperature °C (optional)", text: $temperature) } }.onAppear { guard !initialized else { return }; initialized = true; if let existing { text = existing.text; seconds = existing.timerSeconds.map(String.init) ?? ""; temperature = Format.input(existing.temperatureC) } } }
}
