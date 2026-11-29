import SwiftUI
import PhotosUI
import OpenMealCore

struct PantryView: View {
    @Environment(AppStore.self) private var store
    @State private var search = ""
    @State private var add = false
    var body: some View {
        List {
            Section { NavigationLink("Prepared food", destination: BatchList()); NavigationLink("Shopping", destination: ShoppingView()); NavigationLink("Reconcile pantry", destination: BulkReconciliationView()); NavigationLink("Inventory history", destination: LedgerView()) }
            Section("Ingredients") {
                ForEach(store.state.ingredients.filter { !$0.archived && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }) { ingredient in
                    NavigationLink { IngredientDetail(id: ingredient.id) } label: {
                        HStack {
                            FoodImage(imageID: ingredient.imageID, symbol: "carrot").frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading) { Text(ingredient.name); Text(ingredient.category).font(.caption).foregroundStyle(.secondary) }
                        }.frame(minHeight: 48)
                    }
                }
                if store.state.ingredients.isEmpty { ContentUnavailableView("Your pantry is empty", systemImage: "cabinet", description: Text("Add ingredient definitions, then record what you have.")) }
            }
        }.navigationTitle("Pantry").searchable(text: $search)
            .toolbar { Button("Add ingredient", systemImage: "plus") { add = true } }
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
                Section("Definition") { TextField("Name", text: $ingredient.name); TextField("Category", text: $ingredient.category); TextField("Brand", text: Binding($ingredient.brand, replacingNilWith: "")); UnitPicker(unit: $ingredient.defaultUnit); PhotoField(imageID: $ingredient.imageID, symbol: "carrot") }
                Section("Catalogue details") { TextField("Alternate names, comma separated", text: Binding(get: { ingredient.aliases.joined(separator: ", ") }, set: { ingredient.aliases = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } })); TextField("Barcode (optional)", text: Binding($ingredient.barcode, replacingNilWith: "")) }
                Section("Nutrition per reference quantity") {
                    NumericField(title: "Reference quantity", text: $reference); Picker("Reference unit", selection: $ingredient.referenceUnit) { ForEach(MeasureUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                    Picker("Basis", selection: $ingredient.basis) { ForEach(NutritionBasis.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                    NumericField(title: "Calories (kcal)", text: $calories); NumericField(title: "Protein (g)", text: $protein); NumericField(title: "Carbohydrates (g)", text: $carbs); NumericField(title: "Fat (g)", text: $fat); NumericField(title: "Fiber (g)", text: $fiber)
                    NumericField(title: "Sugar (g)", text: $sugar); NumericField(title: "Sodium (mg)", text: $sodium)
                    TextField("Nutrition source", text: Binding($ingredient.source, replacingNilWith: ""))
                    Text("Leave unavailable nutrients blank. Unknown values remain unknown.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Explicit conversions") { NumericField(title: "One piece weighs (g)", text: $serving); NumericField(title: "Density (g per ml)", text: $density) }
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
    var body: some View {
        if let item = store.ingredient(id) {
            List {
                FoodImage(imageID: item.imageID, symbol: "carrot").frame(maxWidth: .infinity).frame(height: 150).listRowBackground(Color.clear)
                Section("Nutrition per \(Format.number(item.referenceQuantity)) \(item.referenceUnit.rawValue) · \(item.basis.rawValue)") { NutritionSummary(nutrition: .init(values: item.nutrition)); if let source = item.source { Text(source).font(.caption) } }
                Section("Inventory lots") {
                    ForEach(store.state.lots.filter { $0.ingredientID == id }) { lot in NavigationLink { LotDetail(id: lot.id) } label: {
                        VStack(alignment: .leading, spacing: 4) { Text("\(Format.number(lot.remainingQuantity)) \(lot.unit.rawValue) · \(lot.confidence.rawValue)"); Text("\(lot.storage) · Use by \(lot.expiryDate ?? "not set")").font(.caption).foregroundStyle(.secondary) }
                    } }
                    Button("Record purchase", systemImage: "cart.badge.plus") { purchase = true }
                }
            }.navigationTitle(item.name).toolbar { Button("Edit") { edit = true } }
                .sheet(isPresented: $edit) { IngredientEditor(ingredient: item) }
                .sheet(isPresented: $purchase) { PurchaseEditor(ingredientID: id) }
        }
    }
}

struct PurchaseEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let ingredientID: String
    var shoppingID: String? = nil
    @State private var amount = ""
    @State private var price = ""
    @State private var storage = "Refrigerator"
    @State private var expiry = ""
    @State private var notes = ""
    @State private var unit = MeasureUnit.g
    @State private var confidence = QuantityConfidence.exact
    @State private var operationID = UUID().uuidString
    @State private var lotID = UUID().uuidString
    var body: some View {
        SheetFrame(title: "Record purchase", save: save) {
            Form {
                Text(store.ingredient(ingredientID)?.name ?? "Ingredient").font(.headline)
                NumericField(title: "Quantity", text: $amount); UnitPicker(unit: $unit)
                Picker("Confidence", selection: $confidence) { ForEach(QuantityConfidence.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                NumericField(title: "Total price (\(store.state.settings.currency))", text: $price)
                TextField("Storage", text: $storage); TextField("Use by YYYY-MM-DD (optional)", text: $expiry); TextField("Notes", text: $notes)
                Text("Unknown stock cannot be allocated until reconciled. A purchase creates its own lot and ledger entry.").font(.footnote).foregroundStyle(.secondary)
            }
        }.onAppear { unit = store.ingredient(ingredientID)?.defaultUnit ?? .g }
    }
    private func save() {
        if store.commit({ state in
            let quantity = confidence == .unknown ? nil : try Format.decimal(amount)
            let lot = try InventoryLot(id: lotID, ingredientID: ingredientID, originalQuantity: quantity, remainingQuantity: quantity, unit: unit, confidence: confidence, purchaseDate: Format.date(.now, zone: state.settings.timeZone), price: Format.optional(price), currency: state.settings.currency, storage: Format.nonempty(storage, field: "Storage"), expiryDate: expiry.isEmpty ? nil : expiry, notes: notes)
            try InventoryEngine.purchase(state: &state, lot: lot, operationID: operationID)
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
    @State private var storage = ""
    @State private var wasteID = UUID().uuidString
    @State private var reconcileID = UUID().uuidString
    @State private var transferID = UUID().uuidString
    @State private var freezeID = UUID().uuidString
    @State private var unknownID = UUID().uuidString
    var body: some View {
        if let lot = store.state.lots.first(where: { $0.id == id }) {
            Form {
                Section("Stock") { LabeledContent("Remaining", value: "\(Format.number(lot.remainingQuantity)) \(lot.unit.rawValue)"); LabeledContent("Confidence", value: lot.confidence.rawValue); LabeledContent("Storage", value: lot.storage); LabeledContent("Use by", value: lot.expiryDate ?? "Not set"); if lot.confidence != .unknown { Button("Mark quantity unknown") { store.commit { try InventoryEngine.markUnknown(state: &$0, lotID: id, reason: "Quantity needs weighing", operationID: unknownID) } } } }
                Section("Reconcile measured stock") { NumericField(title: "Actual remaining quantity", text: $measured); TextField("Reason", text: $reason); Button("Record reconciliation") { if store.commit({ try InventoryEngine.reconcile(state: &$0, lotID: id, actualQuantity: Format.decimal(measured, allowZero: true), reason: reason, operationID: reconcileID) }) { measured = "" } } }
                Section("Waste") { NumericField(title: "Quantity wasted", text: $waste); Button("Record waste", role: .destructive) { if store.commit({ try InventoryEngine.waste(state: &$0, batchID: nil, lotID: id, quantity: Format.decimal(waste), unit: lot.unit, operationID: wasteID) }) { waste = "" } } }
                Section("Storage") {
                    TextField("New location", text: $storage)
                    Button("Transfer") { if store.commit({ state in
                        try InventoryEngine.transfer(state: &state, lotID: id, batchID: nil, storage: storage, operationID: transferID)
                    }) { storage = "" } }
                    Button(lot.isOpened ? "Mark unopened" : "Mark opened") { store.commit { state in if let i = state.lots.firstIndex(where: { $0.id == id }) { state.lots[i].isOpened.toggle(); state.lots[i].openedDate = state.lots[i].isOpened ? Format.date(.now) : nil } } }
                    Button("Mark frozen") { store.commit { state in try InventoryEngine.transfer(state: &state, lotID: id, batchID: nil, storage: "Freezer", operationID: freezeID, frozenDate: Format.date(.now, zone: state.settings.timeZone)) } }
                }
                Section("History") { ForEach(store.state.transactions.filter { $0.lotID == id }) { TransactionRow(transaction: $0) } }
            }.navigationTitle(store.ingredient(lot.ingredientID)?.name ?? "Lot")
                .onChange(of: waste) { _, _ in wasteID = UUID().uuidString }
                .onChange(of: measured) { _, _ in reconcileID = UUID().uuidString }
                .onChange(of: reason) { _, _ in reconcileID = UUID().uuidString }
                .onChange(of: storage) { _, _ in transferID = UUID().uuidString }
                .onChange(of: lot.confidence) { _, confidence in if confidence != .unknown { unknownID = UUID().uuidString } }
                .onChange(of: lot.storage) { _, location in if location != "Freezer" { freezeID = UUID().uuidString } }
        }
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
            ForEach(store.state.lots.filter { $0.status == "available" }) { lot in
                Section(store.ingredient(lot.ingredientID)?.name ?? "Ingredient") {
                    LabeledContent("Recorded", value: "\(Format.number(lot.remainingQuantity)) \(lot.unit.rawValue) · \(lot.confidence.rawValue)")
                    Text("\(lot.storage) · Purchased \(lot.purchaseDate ?? "unknown") · Lot \(lot.id.suffix(8))").font(.caption).foregroundStyle(.secondary)
                    TextField("Actual remaining (\(lot.unit.rawValue))", text: Binding(get: { measured[lot.id] ?? "" }, set: { measured[lot.id] = $0 })).keyboardType(.decimalPad).accessibilityLabel("Actual remaining \(store.ingredient(lot.ingredientID)?.name ?? "ingredient") in \(lot.unit.rawValue), lot \(lot.id.suffix(8))")
                }
            }
            Button("Review and save adjustments") { confirm = true }.disabled(!measured.values.contains(where: { !$0.isEmpty }))
        }.navigationTitle("Reconcile pantry")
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
            if transaction.kind != .reversal && !store.state.receipts.contains(where: { $0.id == transaction.operationID && $0.reversedBy != nil }) {
                Button("Reverse operation", role: .destructive) { store.commit { try InventoryEngine.reverse(state: &$0, operationID: transaction.operationID, reversalID: UUID().uuidString) } }.font(.caption).frame(minHeight: 44)
            }
        }
    }
}

struct ShoppingView: View {
    @Environment(AppStore.self) private var store
    @State private var purchase: ShoppingListItem?
    @State private var showAdd = false
    var body: some View {
        List {
            Section { Button("Generate upcoming shortages", systemImage: "wand.and.stars") { store.commit { state in
                let today = Format.date(.now, zone: state.settings.timeZone)
                let meals = state.meals.filter { $0.date >= today && $0.status != .skipped && $0.batchID == nil }
                for need in try PlanningEngine.shoppingNeeds(state: state, meals: meals) {
                    if !state.shopping.contains(where: { $0.ingredientID == need.ingredientID && !$0.purchased }) { state.shopping.append(.init(ingredientID: need.ingredientID, name: state.ingredients.first(where: { $0.id == need.ingredientID })?.name ?? need.ingredientID, quantity: need.shortage, unit: need.unit)) }
                }
            } } }
            ForEach(store.state.shopping) { item in
                HStack { VStack(alignment: .leading) { Text(item.name); Text("\(Format.number(item.quantity)) \(item.unit.rawValue)").font(.caption).foregroundStyle(.secondary) }; Spacer(); if item.purchased { Image(systemName: "checkmark.circle.fill").accessibilityLabel("Purchased") } else if item.ingredientID != nil { Button("Buy") { purchase = item }.buttonStyle(.bordered) } else { Button("Mark purchased") { store.commit { state in if let i = state.shopping.firstIndex(where: { $0.id == item.id }) { state.shopping[i].purchased = true } } } } }
            }.onDelete { offsets in store.commit { state in state.shopping.remove(atOffsets: offsets) } }
        }.navigationTitle("Shopping").toolbar { Button("Add", systemImage: "plus") { showAdd = true } }
            .sheet(item: $purchase) { item in if let id = item.ingredientID { PurchaseEditor(ingredientID: id, shoppingID: item.id) } }
            .sheet(isPresented: $showAdd) { ShoppingEditor() }
    }
}
struct ShoppingEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var amount = ""
    @State private var ingredient = ""
    @State private var unit = MeasureUnit.g
    var body: some View { SheetFrame(title: "Shopping item", save: { if store.commit({ state in state.shopping.append(try .init(ingredientID: ingredient.isEmpty ? nil : ingredient, name: Format.nonempty(name, field: "Name"), quantity: Format.decimal(amount), unit: unit)) }) { dismiss() } }) { Form { TextField("Name", text: $name); Picker("Ingredient", selection: $ingredient) { Text("Other item").tag(""); ForEach(store.state.ingredients) { Text($0.name).tag($0.id) } }; NumericField(title: "Quantity", text: $amount); UnitPicker(unit: $unit) } } }
}
