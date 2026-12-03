import SwiftUI
import PhotosUI
import OpenMealCore

struct PantryView: View {
    @Environment(AppStore.self) private var store
    @State private var search = ""
    @State private var add = false
    @State private var category = ""
    @State private var storage = ""
    @State private var showArchived = false
    @State private var hideEmpty = false
    @State private var sort = "name"
    private func visibleIngredients(_ lotsByIngredient: [String: [InventoryLot]]) -> [IngredientDefinition] {
        let expiryDates = lotsByIngredient.mapValues { $0.filter { InventoryStock.hasStock($0) }.compactMap(\.expiryDate).min() ?? "9999-12-31" }
        return store.state.ingredients.filter { ingredient in
            let lots = lotsByIngredient[ingredient.id] ?? []
            let matches = search.isEmpty || ([ingredient.name, ingredient.brand ?? "", ingredient.barcode ?? ""] + ingredient.aliases).contains { $0.localizedCaseInsensitiveContains(search) }
            return (showArchived || !ingredient.archived) && matches && (category.isEmpty || ingredient.category == category) && (storage.isEmpty || lots.contains { $0.storage == storage }) && (!hideEmpty || lots.contains { InventoryStock.hasStock($0) })
        }.sorted { left, right in
            if sort == "category", left.category != right.category { return left.category.localizedStandardCompare(right.category) == .orderedAscending }
            if sort == "expiry" {
                let a = expiryDates[left.id] ?? "9999-12-31", b = expiryDates[right.id] ?? "9999-12-31"
                if a != b { return a < b }
            }
            return left.name == right.name ? left.id < right.id : left.name.localizedStandardCompare(right.name) == .orderedAscending
        }
    }
    var body: some View {
        let lotsByIngredient = Dictionary(grouping: store.state.lots.filter { InventoryStock.isAvailable($0) }, by: \.ingredientID)
        let ingredients = visibleIngredients(lotsByIngredient)
        return List {
            Section {
                NavigationLink("Prepared food", destination: BatchList())
                NavigationLink("Shopping", destination: ShoppingView())
                DisclosureGroup("Manage pantry") {
                    NavigationLink("Reconcile pantry", destination: BulkReconciliationView())
                    NavigationLink("Inventory history", destination: LedgerView())
                }
            }
            Section("Ingredients") {
                ForEach(ingredients) { ingredient in
                    NavigationLink { IngredientDetail(id: ingredient.id) } label: {
                        HStack {
                            FoodImage(imageID: ingredient.imageID, symbol: "carrot").frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ingredient.name)
                                Text(ingredient.category + " · " + Format.stockSummary(InventoryStock.summary(for: ingredient, lots: lotsByIngredient[ingredient.id] ?? [])))
                                    .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("pantry-stock-\(ingredient.id)")
                            }
                        }.frame(minHeight: 48)
                    }
                }
                if store.state.ingredients.isEmpty { ContentUnavailableView("Your pantry is empty", systemImage: "cabinet", description: Text("Tap + to add food, then enter how much you have.")) }
                else if ingredients.isEmpty { Text("No ingredients match these filters.").foregroundStyle(.secondary) }
            }
        }.navigationTitle("Pantry").searchable(text: $search)
            .toolbar {
                Menu {
                    Picker("Category", selection: $category) { Text("All categories").tag(""); ForEach(Array(Set(store.state.ingredients.map(\.category))).sorted(), id: \.self) { Text($0).tag($0) } }
                    Picker("Storage", selection: $storage) { Text("All locations").tag(""); ForEach(Array(Set(store.state.lots.map(\.storage))).sorted(), id: \.self) { Text($0).tag($0) } }
                    Picker("Sort", selection: $sort) { Text("Name").tag("name"); Text("Category").tag("category"); Text("Earliest use by").tag("expiry") }
                    Toggle("Include archived", isOn: $showArchived); Toggle("Hide empty stock", isOn: $hideEmpty)
                } label: { Label("Filter pantry", systemImage: "line.3.horizontal.decrease") }
                Button("Add ingredient", systemImage: "plus") { add = true }
            }
            .sheet(isPresented: $add) { IngredientEditor(ingredient: IngredientDefinition(name: "")) }
    }
}

struct IngredientEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var ingredient: IngredientDefinition
    @State private var calories = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var fiber = ""
    @State private var sugar = ""
    @State private var sodium = ""
    @State private var reference = "100"
    @State private var serving = ""
    @State private var density = ""
    @State private var initialized = false
    var body: some View {
        SheetFrame(title: "Ingredient", save: save) {
            Form {
                Section("Food details") { TextField("Name", text: $ingredient.name); TextField("Category", text: $ingredient.category); TextField("Brand", text: Binding($ingredient.brand, replacingNilWith: "")); UnitPicker(unit: $ingredient.defaultUnit); PhotoField(imageID: $ingredient.imageID, symbol: "carrot") }
                Section { DisclosureGroup("Other names and barcode") { TextField("Alternate names, comma separated", text: Binding(get: { ingredient.aliases.joined(separator: ", ") }, set: { ingredient.aliases = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } })); TextField("Barcode (optional)", text: Binding($ingredient.barcode, replacingNilWith: "")) } }
                Section { DisclosureGroup("Add or edit nutrition") {
                    NumericField(title: "Reference quantity", text: $reference); Picker("Reference unit", selection: $ingredient.referenceUnit) { ForEach(MeasureUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                    Picker("Basis", selection: $ingredient.basis) { ForEach(NutritionBasis.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                    NumericField(title: "Calories (kcal)", text: $calories); NumericField(title: "Protein (g)", text: $protein); NumericField(title: "Carbohydrates (g)", text: $carbs); NumericField(title: "Fat (g)", text: $fat); NumericField(title: "Fiber (g)", text: $fiber)
                    NumericField(title: "Sugar (g)", text: $sugar); NumericField(title: "Sodium (mg)", text: $sodium)
                    Picker("Nutrition status", selection: $ingredient.nutritionKind) {
                        Text("Unspecified / missing reference").tag(NutritionReferenceKind?.none)
                        Text("Generic estimated nutrition").tag(NutritionReferenceKind?.some(.genericEstimate))
                        Text("Verified product label").tag(NutritionReferenceKind?.some(.productLabel))
                    }
                    TextField("Nutrition source", text: Binding($ingredient.source, replacingNilWith: ""))
                    Text("Leave unavailable nutrients blank. Unknown values remain unknown.").font(.footnote).foregroundStyle(.secondary)
                } }
                Section { DisclosureGroup("Weight per piece") {
                    NumericField(title: "Edible weight per piece (g)", text: $serving)
                    Picker("Serving weight confidence", selection: $ingredient.servingWeightConfidence) {
                        Text("Not classified").tag(QuantityConfidence?.none)
                        Text("Measured").tag(QuantityConfidence?.some(.exact))
                        Text("Estimated standard serving").tag(QuantityConfidence?.some(.estimated))
                    }
                    TextField("Serving weight source", text: Binding($ingredient.servingWeightSource, replacingNilWith: ""))
                    Text("A standard serving estimates planned nutrition. Enter actual edible grams when weighed; stock remains in its recorded unit.").font(.footnote).foregroundStyle(.secondary)
                } }
                Section { DisclosureGroup("Convert grams and millilitres") {
                    NumericField(title: "Density (g per ml)", text: $density)
                    Picker("Density confidence", selection: $ingredient.densityConfidence) {
                        Text("Not classified").tag(QuantityConfidence?.none)
                        Text("Measured / verified").tag(QuantityConfidence?.some(.exact))
                        Text("Estimated").tag(QuantityConfidence?.some(.estimated))
                    }
                    TextField("Density source", text: Binding($ingredient.densitySource, replacingNilWith: ""))
                    Text("Leave blank to keep grams and millilitres separate. One litre is not assumed to equal 1,000 g.").font(.footnote).foregroundStyle(.secondary)
                } }
                Section { TextField("Notes", text: Binding($ingredient.notes, replacingNilWith: ""), axis: .vertical); Toggle("Archived", isOn: $ingredient.archived) }
            }
        }.onAppear {
            guard !initialized else { return }; initialized = true
            reference = Format.input(ingredient.referenceQuantity); calories = Format.input(ingredient.nutrition.calories); protein = Format.input(ingredient.nutrition.protein); carbs = Format.input(ingredient.nutrition.carbohydrates); fat = Format.input(ingredient.nutrition.fat); fiber = Format.input(ingredient.nutrition.fiber); serving = Format.input(ingredient.servingWeightGrams); density = Format.input(ingredient.densityGramsPerML)
            sugar = Format.input(ingredient.nutrition.sugar); sodium = Format.input(ingredient.nutrition.sodium)
        }
    }
    private func save() {
        if store.commit({ state in
            ingredient.name = try Format.nonempty(ingredient.name, field: "Name")
            ingredient.referenceQuantity = try Format.decimal(reference)
            ingredient.nutrition = try NutritionValues(calories: Format.optional(calories), protein: Format.optional(protein), carbohydrates: Format.optional(carbs), fat: Format.optional(fat), fiber: Format.optional(fiber), sugar: Format.optional(sugar), sodium: Format.optional(sodium))
            ingredient.servingWeightGrams = try Format.optional(serving); ingredient.densityGramsPerML = try Format.optional(density)
            if ingredient.servingWeightGrams == nil { ingredient.servingWeightConfidence = nil; ingredient.servingWeightSource = nil }
            if ingredient.densityGramsPerML == nil { ingredient.densityConfidence = nil; ingredient.densitySource = nil }
            if let index = state.ingredients.firstIndex(where: { $0.id == ingredient.id }) { state.ingredients[index] = ingredient } else { state.ingredients.append(ingredient) }
        }) { dismiss() }
    }
}

extension Binding where Value == String {
    init(_ optional: Binding<String?>, replacingNilWith replacement: String) { self.init(get: { optional.wrappedValue ?? replacement }, set: { optional.wrappedValue = $0.isEmpty ? nil : $0 }) }
}

struct IngredientDetail: View {
    @Environment(AppStore.self) private var store
    let id: String
    @State private var edit = false
    @State private var purchase = false
    @State private var openingStock = false
    @State private var shoppingPreferences = false
    var body: some View {
        if let item = store.ingredient(id) {
            let stock = InventoryStock.summary(for: item, lots: store.state.lots)
            List {
                if item.imageID != nil { FoodImage(imageID: item.imageID, symbol: "carrot").frame(maxWidth: .infinity).frame(height: 120).listRowBackground(Color.clear) }
                Section("Stock") {
                    Text(Format.stockSummary(stock)).accessibilityIdentifier("ingredient-stock-\(id)")
                    Button("Record purchase", systemImage: "cart.badge.plus") { purchase = true }
                    Button("Add existing stock", systemImage: "shippingbox") { openingStock = true }
                    if !stock.unconvertedUnits.isEmpty { Text("Some stock is shown separately because a unit conversion has not been recorded.").font(.caption).foregroundStyle(.secondary) }
                }
                Section { DisclosureGroup("Nutrition per \(Format.number(item.referenceQuantity)) \(item.referenceUnit.rawValue)") { NutritionSummary(nutrition: .init(values: item.nutrition, referenceKinds: item.nutritionKind.map { [$0] })); if let source = item.source { Text(source).font(.caption) }
                    if let weight = item.servingWeightGrams { Text("Edible weight per piece: \(item.servingWeightConfidence == .estimated ? "≈" : "")\(Format.number(weight)) g").font(.caption); if let source = item.servingWeightSource { Text(source).font(.caption) } }
                    if let density = item.densityGramsPerML { Text("Density: \(item.densityConfidence == .estimated ? "≈" : "")\(Format.number(density)) g/ml").font(.caption); if let source = item.densitySource { Text(source).font(.caption) } } } }
                Section("Your packs & containers") {
                    ForEach(store.state.lots.filter { $0.ingredientID == id }) { lot in NavigationLink { LotDetail(id: lot.id) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(Format.lotQuantity(lot)) · \(lot.confidence.rawValue)")
                            Text("\(lot.storage) · Use by \(lot.expiryDate ?? "not set")").font(.caption).foregroundStyle(.secondary)
                            if !InventoryStock.isAvailable(lot) { Text("Excluded from usable stock · \(lot.status)").font(.caption).foregroundStyle(.secondary) }
                        }
                    }.accessibilityLabel("\(item.name), \(lot.storage), use by \(lot.expiryDate ?? "not set")")
                        .accessibilityValue("\(Format.lotQuantity(lot)), \(lot.confidence.rawValue)").accessibilityIdentifier("pantry-lot-\(lot.id)") }
                }
                Section { Button("Shopping preferences", systemImage: "cart") { shoppingPreferences = true } }
            }.navigationTitle(item.name).toolbar { Button("Edit") { edit = true } }
                .sheet(isPresented: $edit) { IngredientEditor(ingredient: item) }
                .sheet(isPresented: $purchase) { PurchaseEditor(ingredientID: id) }
                .sheet(isPresented: $openingStock) { PurchaseEditor(ingredientID: id, isExistingStock: true) }
                .sheet(isPresented: $shoppingPreferences) { ShoppingPreferenceEditor(ingredientID: id) }
        }
    }
}

struct ShoppingPreferenceEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let ingredientID: String
    @State private var enabled = false
    @State private var minimum = ""
    @State private var package = ""
    @State private var price = ""
    @State private var currency = ""
    @State private var shop = ""
    @State private var unit = MeasureUnit.g
    @State private var initialized = false
    var body: some View {
        SheetFrame(title: "Shopping preferences", save: save) {
            Form {
                Text(store.ingredient(ingredientID)?.name ?? "Ingredient").font(.headline)
                Toggle("Use shopping preferences", isOn: $enabled)
                if enabled {
                    Section("Pantry reserve") {
                        NumericField(title: "Minimum to keep (optional)", text: $minimum)
                        UnitPicker(unit: $unit)
                        Text("Reserve is added to upcoming meal requirements. Blank means no reserve; unknown stock needs reconciliation.").font(.caption).foregroundStyle(.secondary)
                    }
                    Section("Purchase suggestions") {
                        NumericField(title: "Package size (optional)", text: $package)
                        Text("Package size uses the unit above. Suggestions round up to whole packages; exact shortages stay visible.").font(.caption).foregroundStyle(.secondary)
                        TextField("Preferred store (optional)", text: $shop)
                        NumericField(title: "Price per package (optional)", text: $price)
                        TextField("Currency", text: $currency).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    }
                }
            }
        }.onAppear {
            guard !initialized else { return }; initialized = true
            unit = store.ingredient(ingredientID)?.defaultUnit ?? .g; currency = store.state.settings.currency
            if let preference = store.ingredient(ingredientID)?.shoppingPreference {
                enabled = true; unit = preference.unit; minimum = Format.input(preference.minimumQuantity); package = Format.input(preference.packageQuantity); price = Format.input(preference.packagePrice); shop = preference.preferredStore ?? ""; currency = preference.currency
            }
        }
    }
    private func save() {
        if store.commit({ state in
            guard let index = state.ingredients.firstIndex(where: { $0.id == ingredientID }) else { throw DomainError("Ingredient no longer exists.") }
            let location = shop.trimmingCharacters(in: .whitespacesAndNewlines)
            state.ingredients[index].shoppingPreference = enabled ? try ShoppingPreference(unit: unit, minimumQuantity: Format.optional(minimum), packageQuantity: Format.optional(package), preferredStore: location.isEmpty ? nil : location, packagePrice: Format.optional(price), currency: Format.nonempty(currency, field: "Currency").uppercased()) : nil
        }) { dismiss() }
    }
}

struct PurchaseEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let ingredientID: String
    var shoppingID: String? = nil
    var isExistingStock = false
    @State private var amount = ""
    @State private var price = ""
    @State private var currency = ""
    @State private var purchaseDate = ""
    @State private var storage = "Refrigerator"
    @State private var expiry = ""
    @State private var notes = ""
    @State private var unit = MeasureUnit.g
    @State private var confidence = QuantityConfidence.exact
    @State private var operationID = UUID().uuidString
    @State private var lotID = UUID().uuidString
    @State private var initialized = false
    var body: some View {
        SheetFrame(title: isExistingStock ? "Add existing stock" : "Record purchase", save: save) {
            Form {
                Text(store.ingredient(ingredientID)?.name ?? "Ingredient").font(.headline)
                NumericField(title: isExistingStock ? "Remaining quantity" : "Quantity", text: $amount).disabled(confidence == .unknown); UnitPicker(unit: $unit)
                Picker("Confidence", selection: $confidence) { ForEach(QuantityConfidence.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                TextField("Purchase YYYY-MM-DD (optional)", text: $purchaseDate).keyboardType(.numbersAndPunctuation)
                NumericField(title: "Total price (optional)", text: $price)
                TextField("Currency", text: $currency).textInputAutocapitalization(.characters).autocorrectionDisabled()
                TextField("Storage", text: $storage); TextField("Use by YYYY-MM-DD (optional)", text: $expiry); TextField("Notes", text: $notes)
                Text(isExistingStock ? "Record what remains. Leave unknown dates and price blank. Existing stock creates a balance adjustment, not a purchase." : "A purchase creates its own lot and ledger entry. Leave the date blank if unknown.").font(.footnote).foregroundStyle(.secondary)
                if confidence == .unknown { Text("Unknown stock cannot be allocated until reconciled.").font(.footnote).foregroundStyle(.secondary) }
            }
        }.onAppear {
            guard !initialized else { return }; initialized = true
            unit = store.ingredient(ingredientID)?.defaultUnit ?? .g
            currency = store.state.settings.currency
            purchaseDate = isExistingStock ? "" : Format.date(.now, zone: store.state.settings.timeZone)
            if let shoppingID, let item = store.state.shopping.first(where: { $0.id == shoppingID }) { amount = Format.input(item.quantity); unit = item.unit }
        }
    }
    private func save() {
        if store.commit({ state in
            let quantity = confidence == .unknown ? nil : try Format.decimal(amount)
            let date = purchaseDate.trimmingCharacters(in: .whitespacesAndNewlines)
            let expiryDate = expiry.trimmingCharacters(in: .whitespacesAndNewlines)
            let code = try Format.nonempty(currency, field: "Currency").uppercased()
            if !date.isEmpty { try DateRules.validateDate(date) }
            if !expiryDate.isEmpty { try DateRules.validateDate(expiryDate) }
            guard code.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil else { throw DomainError("Enter a three-letter currency code.") }
            let lot = try InventoryLot(id: lotID, ingredientID: ingredientID, originalQuantity: isExistingStock ? nil : quantity, remainingQuantity: quantity, unit: unit, confidence: confidence, purchaseDate: date.isEmpty ? nil : date, price: Format.optional(price), currency: code, storage: Format.nonempty(storage, field: "Storage"), expiryDate: expiryDate.isEmpty ? nil : expiryDate, notes: notes)
            if isExistingStock { try InventoryEngine.addOpeningBalance(state: &state, lot: lot, operationID: operationID) }
            else { try InventoryEngine.purchase(state: &state, lot: lot, operationID: operationID) }
            if let shoppingID, let i = state.shopping.firstIndex(where: { $0.id == shoppingID }) { state.shopping[i].purchased = true }
        }) { dismiss() }
    }
}

struct LotDetail: View {
    @Environment(AppStore.self) private var store
    let id: String
    @State private var measured = ""
    @State private var reason = ""
    @State private var waste = ""
    @State private var spoiled = false
    @State private var storage = ""
    @State private var wasteID = UUID().uuidString
    @State private var reconcileID = UUID().uuidString
    @State private var transferID = UUID().uuidString
    @State private var freezeID = UUID().uuidString
    @State private var unknownID = UUID().uuidString
    @State private var editDetails = false
    var body: some View {
        if let lot = store.state.lots.first(where: { $0.id == id }) {
            Form {
                Section("Stock") { LabeledContent("Remaining", value: Format.lotQuantity(lot)); LabeledContent("Confidence", value: lot.confidence.rawValue); LabeledContent("Storage", value: lot.storage); LabeledContent("Use by", value: lot.expiryDate ?? "Not set"); if lot.confidence != .unknown { Button("Mark quantity unknown") { store.commit { try InventoryEngine.markUnknown(state: &$0, lotID: id, reason: "Quantity needs weighing", operationID: unknownID) } } } }
                DisclosureGroup("Purchase details") {
                    LabeledContent("Purchase date", value: lot.purchaseDate ?? "Unknown")
                    LabeledContent("Originally recorded", value: "\(Format.number(lot.originalQuantity)) \(lot.unit.rawValue)")
                    LabeledContent("Total price", value: lot.price.map { Format.number($0) + " " + lot.currency } ?? "Unknown")
                    if let notes = lot.notes, !notes.isEmpty { Text(notes).font(.subheadline) }
                }
                Section("Reconcile measured stock") { NumericField(title: "Actual remaining quantity", text: $measured); TextField("Reason", text: $reason); Button("Record reconciliation") { if store.commit({ try InventoryEngine.reconcile(state: &$0, lotID: id, actualQuantity: Format.decimal(measured, allowZero: true), reason: reason, operationID: reconcileID) }) { measured = "" } } }
                Section("Waste & spoilage") { NumericField(title: "Quantity removed", text: $waste); Toggle("Spoiled food", isOn: $spoiled); Button(spoiled ? "Record spoilage" : "Record waste", role: .destructive) { if store.commit({ try InventoryEngine.waste(state: &$0, batchID: nil, lotID: id, quantity: Format.decimal(waste), unit: lot.unit, operationID: wasteID, isSpoilage: spoiled) }) { waste = "" } } }
                Section("Storage") {
                    TextField("New location", text: $storage)
                    Button("Transfer") { if store.commit({ state in
                        try InventoryEngine.transfer(state: &state, lotID: id, batchID: nil, storage: storage, operationID: transferID)
                    }) { storage = "" } }
                    Button(lot.isOpened ? "Mark unopened" : "Mark opened") { store.commit { state in if let i = state.lots.firstIndex(where: { $0.id == id }) { state.lots[i].isOpened.toggle(); state.lots[i].openedDate = state.lots[i].isOpened ? Format.date(.now, zone: state.settings.timeZone) : nil } } }
                    Button("Mark frozen") { store.commit { state in try InventoryEngine.transfer(state: &state, lotID: id, batchID: nil, storage: "Freezer", operationID: freezeID, frozenDate: Format.date(.now, zone: state.settings.timeZone)) } }
                }
                Section("History") { ForEach(store.state.transactions.filter { $0.lotID == id }) { TransactionRow(transaction: $0) } }
            }.keyboardDismissal().navigationTitle(store.ingredient(lot.ingredientID)?.name ?? "Lot")
                .toolbar { Button("Edit lot details") { editDetails = true } }
                .sheet(isPresented: $editDetails) { LotMetadataEditor(id: id) }
                .onChange(of: waste) { _, _ in wasteID = UUID().uuidString }
                .onChange(of: spoiled) { _, _ in wasteID = UUID().uuidString }
                .onChange(of: measured) { _, _ in reconcileID = UUID().uuidString }
                .onChange(of: reason) { _, _ in reconcileID = UUID().uuidString }
                .onChange(of: storage) { _, _ in transferID = UUID().uuidString }
                .onChange(of: lot.confidence) { _, confidence in if confidence != .unknown { unknownID = UUID().uuidString } }
                .onChange(of: lot.storage) { _, location in if location != "Freezer" { freezeID = UUID().uuidString } }
        }
    }
}

struct LotMetadataEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var purchaseDate = ""
    @State private var expiryDate = ""
    @State private var price = ""
    @State private var currency = ""
    @State private var notes = ""
    @State private var initialized = false
    @State private var operationID = UUID().uuidString
    var body: some View {
        SheetFrame(title: "Lot details", save: save) {
            Form {
                if let lot = store.state.lots.first(where: { $0.id == id }) {
                    Section("Current stock") {
                        Text(store.ingredient(lot.ingredientID)?.name ?? "Ingredient").font(.headline)
                        LabeledContent("Remaining", value: Format.lotQuantity(lot))
                        Text("Use reconciliation to correct quantities. These fields update dates, price and notes.").font(.caption).foregroundStyle(.secondary)
                    }
                    Section("Dates & purchase") {
                        TextField("Purchase YYYY-MM-DD (optional)", text: $purchaseDate).keyboardType(.numbersAndPunctuation)
                        TextField("Use by YYYY-MM-DD (optional)", text: $expiryDate).keyboardType(.numbersAndPunctuation)
                        NumericField(title: "Total purchase price (optional)", text: $price)
                        TextField("Currency", text: $currency).textInputAutocapitalization(.characters).autocorrectionDisabled()
                        Text("Leave dates and price blank when unknown.").font(.caption).foregroundStyle(.secondary)
                    }
                    Section { TextField("Notes", text: $notes, axis: .vertical) }
                } else { Text("This inventory lot no longer exists.").foregroundStyle(.secondary) }
            }
        }.onAppear {
            guard !initialized else { return }; initialized = true
            if let lot = store.state.lots.first(where: { $0.id == id }) { purchaseDate = lot.purchaseDate ?? ""; expiryDate = lot.expiryDate ?? ""; price = Format.input(lot.price); currency = lot.currency; notes = lot.notes ?? "" }
        }
    }
    private func optionalText(_ value: String) -> String? { let text = value.trimmingCharacters(in: .whitespacesAndNewlines); return text.isEmpty ? nil : text }
    private func save() {
        if store.commit({ state in
            try InventoryEngine.updateLotDetails(state: &state, lotID: id, purchaseDate: optionalText(purchaseDate), expiryDate: optionalText(expiryDate), price: Format.optional(price), currency: Format.nonempty(currency, field: "Currency").uppercased(), notes: optionalText(notes), operationID: operationID)
        }) { dismiss() }
    }
}

enum BulkReconciler {
    static func apply(state: inout StoreState, measured: [String: String], reason: String, operationIDs: [String: String]) throws {
        let entries = measured.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.sorted { $0.key < $1.key }
        guard !entries.isEmpty else { throw DomainError("Enter at least one actual quantity. Blank lots remain unchanged.") }
        for (lotID, value) in entries {
            guard let operationID = operationIDs[lotID] else { throw DomainError("Reconciliation draft expired. Reopen the form.") }
            try InventoryEngine.reconcile(state: &state, lotID: lotID, actualQuantity: Format.decimal(value, allowZero: true), reason: reason, operationID: operationID)
        }
    }
}

struct BulkReconciliationView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var measured: [String: String] = [:]
    @State private var operationIDs: [String: String] = [:]
    @State private var reason = ""
    @State private var confirm = false
    var body: some View {
        Form {
            Section {
                Text("Enter measured stock for any lots you have checked. Blank fields stay unchanged. All entered adjustments save together, with ledger history for each lot.").font(.subheadline).foregroundStyle(.secondary)
                TextField("Reason (optional)", text: $reason)
            }
            ForEach(store.state.lots.filter { InventoryStock.isAvailable($0) }) { lot in
                Section(store.ingredient(lot.ingredientID)?.name ?? "Ingredient") {
                    LabeledContent("Recorded", value: "\(Format.lotQuantity(lot)) · \(lot.confidence.rawValue)")
                    Text("\(lot.storage) · Purchased \(lot.purchaseDate ?? "unknown") · Lot \(lot.id.suffix(8))").font(.caption).foregroundStyle(.secondary)
                    TextField("Actual remaining (\(lot.unit.rawValue))", text: Binding(get: { measured[lot.id] ?? "" }, set: { measured[lot.id] = $0 })).keyboardType(.decimalPad).accessibilityLabel("Actual remaining \(store.ingredient(lot.ingredientID)?.name ?? "ingredient") in \(lot.unit.rawValue), lot \(lot.id.suffix(8))")
                }
            }
            Button("Review and save adjustments") { confirm = true }.disabled(!measured.values.contains(where: { !$0.isEmpty }))
        }.keyboardDismissal().navigationTitle("Reconcile pantry")
            .onAppear { for lot in store.state.lots where operationIDs[lot.id] == nil { operationIDs[lot.id] = UUID().uuidString } }
            .confirmationDialog("Save all entered measured quantities?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Save reconciliation") { if store.commit({ try BulkReconciler.apply(state: &$0, measured: measured, reason: reason, operationIDs: operationIDs) }) { dismiss() } }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Every adjustment will be recorded. If any entry is invalid, none of the adjustments will be saved.") }
    }
}

struct LedgerView: View {
    @Environment(AppStore.self) private var store
    var body: some View { List(store.state.transactions.reversed()) { TransactionRow(transaction: $0) }.navigationTitle("Inventory history") }
}
struct TransactionRow: View {
    @Environment(AppStore.self) private var store
    let transaction: InventoryTransaction
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(transaction.kind.rawValue.capitalized) · \(Format.number(transaction.quantity)) \(transaction.unit.rawValue)")
            Text(transaction.reason).font(.caption).foregroundStyle(.secondary)
            Text(transaction.timestamp, style: .date).font(.caption).foregroundStyle(.secondary)
            if transaction.kind != .reversal && store.state.receipts.contains(where: { $0.id == transaction.operationID && $0.reversedBy == nil && $0.undo != nil }) {
                Button("Reverse operation", role: .destructive) { store.commit { try InventoryEngine.reverse(state: &$0, operationID: transaction.operationID, reversalID: UUID().uuidString) } }.font(.caption).frame(minHeight: 44)
            }
        }
    }
}

struct ShoppingView: View {
    @Environment(AppStore.self) private var store
    @State private var purchase: ShoppingListItem?
    @State private var showAdd = false
    @State private var editing: ShoppingListItem?
    @State private var forecast: ShoppingForecast?
    @State private var grouping = "category"
    private var groupNames: [String] { Array(Set(store.state.shopping.map(groupName))).sorted() }
    private func groupName(_ item: ShoppingListItem) -> String { grouping == "store" ? (item.store.flatMap { $0.isEmpty ? nil : $0 } ?? "No store") : item.category }
    private var shareText: String { store.state.shopping.map { "\($0.purchased ? "[x]" : "[ ]") \($0.name) · \(Format.number($0.quantity)) \($0.unit.rawValue)\($0.store.map { " · " + $0 } ?? "")" }.joined(separator: "\n") }
    var body: some View {
        List {
            Section {
                Button("Review next 7 days' shortages", systemImage: "cart") { do { forecast = try ShoppingListPlanner.preview(state: store.state) } catch { store.error = error.localizedDescription } }
                Text(store.state.settings.activePlanID == nil ? "Uses nonarchived plans. Prepared food and pantry stock offset demand." : "Uses the active plan. Prepared food and pantry stock offset demand.").font(.caption).foregroundStyle(.secondary)
                Picker("Group by", selection: $grouping) { Text("Category").tag("category"); Text("Store").tag("store") }.pickerStyle(.segmented)
            }
            ForEach(groupNames, id: \.self) { group in
                Section(group) { ForEach(store.state.shopping.filter { groupName($0) == group }) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) { Text(item.name); Text("\(Format.number(item.quantity)) \(item.unit.rawValue)").font(.caption).foregroundStyle(.secondary); if let notes = item.notes, !notes.isEmpty { Text(notes).font(.caption).foregroundStyle(.secondary) } }
                        Spacer()
                        if item.purchased { Image(systemName: "checkmark.circle.fill").accessibilityLabel("Purchased") }
                        else {
                            if item.ingredientID != nil { Button("Buy") { purchase = item }.buttonStyle(.bordered) }
                            Menu { Button("Edit quantity & details") { editing = item }; if item.ingredientID == nil { Button("Mark purchased") { store.commit { state in if let i = state.shopping.firstIndex(where: { $0.id == item.id }) { state.shopping[i].purchased = true } } } } } label: { Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44) }.accessibilityLabel("Actions for \(item.name)")
                        }
                    }.swipeActions { Button("Remove", role: .destructive) { store.commit { $0.shopping.removeAll { $0.id == item.id } } } }
                } }
            }
        }.navigationTitle("Shopping").toolbar { ShareLink(item: shareText) { Label("Share list", systemImage: "square.and.arrow.up") }.disabled(store.state.shopping.isEmpty); Button("Add", systemImage: "plus") { showAdd = true } }
            .sheet(item: $purchase) { item in if let id = item.ingredientID { PurchaseEditor(ingredientID: id, shoppingID: item.id) } }
            .sheet(isPresented: $showAdd) { ShoppingEditor() }
            .sheet(item: $editing) { ShoppingEditor(existing: $0) }
            .sheet(isPresented: Binding(get: { forecast != nil }, set: { if !$0 { forecast = nil } })) {
                NavigationStack { if let forecast {
                    List {
                        Section("\(forecast.from)–\(forecast.through)") { Text("\(forecast.mealCount) scheduled meals"); Text("Includes configured pantry reserves. Replaces \(forecast.replacedItemCount) unpurchased rows for these ingredients and staples, including manual quantities. Purchased and unrelated items stay.").font(.footnote) }
                        Section("Required, available & shortage") {
                            ForEach(forecast.needs) { need in VStack(alignment: .leading, spacing: 4) {
                                Text(need.name).font(.headline)
                                Text("Need \(Format.number(need.required)) · available \(Format.number(need.available)) · shortage \(Format.number(need.shortage)) \(need.unit.rawValue)").font(.subheadline)
                                Text("Suggested purchase: \(Format.number(need.suggestedPurchase)) \(need.unit.rawValue)").font(.subheadline)
                                if let shop = need.preferredStore { Text(shop).font(.caption) }
                                if let price = need.estimatedPrice, let currency = need.currency { Text("Estimated price: \(Format.number(price)) \(currency)").font(.caption) }
                                ForEach(need.warnings, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
                            } }
                            if forecast.needs.isEmpty { Text("Prepared food covers these meals, or no meals are scheduled.") }
                        }
                        Button("Replace reviewed items") { if store.commit({ try ShoppingListPlanner.apply(state: &$0, preview: forecast) }) { self.forecast = nil } }
                    }.operationErrors().navigationTitle("Shopping preview").toolbar { Button("Cancel") { self.forecast = nil } }
                } }
            }
    }
}
struct ShoppingEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var existing: ShoppingListItem? = nil
    @State private var name = ""
    @State private var amount = ""
    @State private var ingredient = ""
    @State private var unit = MeasureUnit.g
    @State private var shop = ""
    @State private var category = "Other"
    @State private var notes = ""
    @State private var initialized = false
    @State private var itemID = UUID().uuidString
    var body: some View {
        SheetFrame(title: "Shopping item", save: {
            if store.commit({ state in
                let item = try ShoppingListItem(id: existing?.id ?? itemID, ingredientID: ingredient.isEmpty ? nil : ingredient, name: Format.nonempty(name, field: "Name"), quantity: Format.decimal(amount), unit: unit, store: shop.isEmpty ? nil : shop, category: category, purchased: existing?.purchased ?? false, notes: notes.isEmpty ? nil : notes)
                if let index = state.shopping.firstIndex(where: { $0.id == item.id }) { state.shopping[index] = item } else { state.shopping.append(item) }
            }) { dismiss() }
        }) { Form { TextField("Name", text: $name); Picker("Ingredient", selection: $ingredient) { Text("Other item").tag(""); ForEach(store.state.ingredients) { Text($0.name).tag($0.id) } }; NumericField(title: "Purchase quantity", text: $amount); UnitPicker(unit: $unit); TextField("Store", text: $shop); TextField("Category", text: $category); TextField("Notes", text: $notes, axis: .vertical) } }
            .onAppear { guard !initialized else { return }; initialized = true; if let existing { name = existing.name; ingredient = existing.ingredientID ?? ""; amount = Format.input(existing.quantity); unit = existing.unit; shop = existing.store ?? ""; category = existing.category; notes = existing.notes ?? "" } }
            .onChange(of: ingredient) { old, id in if (existing == nil || !old.isEmpty), old != id, let definition = store.ingredient(id) { if name.isEmpty { name = definition.name }; category = definition.category; unit = definition.defaultUnit } }
    }
}
