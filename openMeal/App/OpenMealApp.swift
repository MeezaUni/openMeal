import SwiftUI
import SwiftData
import OpenMealCore
import UIKit

@main struct OpenMealApp: App {
    @State private var store: AppStore?
    @State private var startupError: String?
    init() {
        do {
            let testMemory = ProcessInfo.processInfo.arguments.contains("--ui-testing")
            let container = try AppStore.container(inMemory: testMemory)
            let loadedStore = try AppStore(container: container)
            #if DEBUG
            if testMemory {
                for key in ["OPENMEAL_UI_TEST_PANTRY", "OPENMEAL_UI_TEST_DOCUMENT"] {
                    if let fixture = ProcessInfo.processInfo.environment[key] {
                        try loadedStore.transaction { state in _ = try PlanImporter.apply(data: Data(fixture.utf8), state: &state) }
                    }
                }
                if let fixture = ProcessInfo.processInfo.environment["OPENMEAL_UI_TEST_STATE"] {
                    let syntheticState = try CoreJSON.decoder().decode(StoreState.self, from: Data(fixture.utf8))
                    try PlanImporter.validateState(syntheticState)
                    try loadedStore.restore(syntheticState)
                }
            }
            #endif
            _store = State(initialValue: loadedStore)
        } catch { _startupError = State(initialValue: error.localizedDescription) }
    }
    var body: some Scene {
        WindowGroup {
            if let store { RootView().environment(store) }
            else {
                ContentUnavailableView {
                    Label("Database could not open", systemImage: "externaldrive.badge.exclamationmark")
                } description: { Text(startupError ?? "Unknown storage error") } actions: {
                    Text("Your existing data has been retained. Check free storage and reopen the app. No database was reset.").font(.footnote)
                }.padding()
            }
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = 0
    @State private var notificationRoute: NotificationRoute?
    var body: some View {
        @Bindable var store = store
        TabView(selection: $tab) {
            Tab("Today", systemImage: "sun.max", value: 0) { NavigationStack { TodayView() } }
            Tab("Plan", systemImage: "calendar", value: 1) { NavigationStack { PlanView() } }
            Tab("Log", systemImage: "plus.circle.fill", value: 2) { NavigationStack { LogView() } }
            Tab("Pantry", systemImage: "cabinet", value: 3) { NavigationStack { PantryView() } }
            Tab("Stats", systemImage: "chart.xyaxis.line", value: 4) { NavigationStack { StatsView() } }
        }
        .tint(MealStyle.accent)
        .preferredColorScheme(store.state.settings.appearance == "dark" ? .dark : store.state.settings.appearance == "light" ? .light : nil)
        .operationErrors()
        .task { await NativeNotifications.shared.refresh(state: store.state) }
        .onChange(of: store.state) { _, state in Task { await NativeNotifications.shared.refresh(state: state) } }
        .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await NativeNotifications.shared.refresh(state: store.state) } } }
        .onChange(of: NativeNotifications.shared.route) { _, route in
            guard let route else { return }
            if route == "plan" { tab = 1 } else if route == "pantry" { tab = 3 } else if route == "log" { tab = 2 } else if route == "today" { tab = 0 } else { notificationRoute = NotificationRoute(id: route) }
            NativeNotifications.shared.route = nil
        }
        .sheet(item: $notificationRoute) { route in NavigationStack { NotificationDestination(route: route.id).toolbar { Button("Done") { notificationRoute = nil } } }.operationErrors() }
    }
}

struct NotificationRoute: Identifiable { let id: String }
struct NotificationDestination: View {
    let route: String
    var body: some View {
        if route.hasPrefix("meal:") { MealDetail(id: String(route.dropFirst(5))) }
        else if route.hasPrefix("task:") { PreparationTaskDetail(id: String(route.dropFirst(5))) }
        else if route.hasPrefix("lot:") { LotDetail(id: String(route.dropFirst(4))) }
        else if route == "shopping" { ShoppingView() }
        else { Form { TimerList() }.navigationTitle("Cooking timers") }
    }
}

struct SheetFrame<Content: View>: View {
    let title: String
    var save: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            content().operationErrors().keyboardDismissal().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).fontWeight(.semibold) } }
        }
    }
}

struct OperationErrorBanner: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        if let message = store.error {
            HStack(alignment: .top, spacing: MealStyle.rowSpacing) {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.red).accessibilityHidden(true).padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Could not complete action").font(.subheadline.weight(.semibold))
                    Text(message).font(.subheadline).fixedSize(horizontal: false, vertical: true).accessibilityLabel("Error. " + message).accessibilityIdentifier("operation-error-message")
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { store.error = nil } label: { Image(systemName: "xmark").frame(minWidth: MealStyle.minimumControlSize, minHeight: MealStyle.minimumControlSize) }.buttonStyle(.borderless).accessibilityLabel("Dismiss error")
            }.padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8).background(Color(.secondarySystemGroupedBackground)).accessibilityElement(children: .contain)
        }
    }
}

struct OperationErrors: ViewModifier {
    func body(content: Content) -> some View { content.safeAreaInset(edge: .top, spacing: 0) { OperationErrorBanner() } }
}
extension View {
    func operationErrors() -> some View { modifier(OperationErrors()) }
    func keyboardDismissal() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done typing") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
            }
        }
    }
}

struct NutritionSummary: View {
    let nutrition: NutritionEstimate
    private func nutrient(_ label: String, _ key: KeyPath<NutritionValues, Decimal?>, unit: String) -> String {
        if let complete = nutrition.values[keyPath: key] { return "\(label): \(Format.number(complete)) \(unit)" }
        if let known = nutrition.knownValues?[keyPath: key] { return "\(label): Known subtotal \(Format.number(known)) \(unit)" }
        return "\(label): Unknown"
    }
    private var incomplete: Bool {
        [nutrition.values.calories, nutrition.values.protein, nutrition.values.carbohydrates, nutrition.values.fat].contains { $0 == nil }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(nutrient("Calories", \.calories, unit: "kcal")).font(.title2.weight(.semibold))
            VStack(alignment: .leading, spacing: 4) {
                Text(nutrient("Protein", \.protein, unit: "g"))
                Text(nutrient("Carbs", \.carbohydrates, unit: "g"))
                Text(nutrient("Fat", \.fat, unit: "g"))
            }.font(.subheadline).foregroundStyle(.secondary)
            if incomplete { Text("Nutrition incomplete. Known subtotals include only calculated contributions.").font(.caption).foregroundStyle(.secondary) }
            if !nutrition.warnings.isEmpty {
                DisclosureGroup("Nutrition details") { ForEach(Array(Set(nutrition.warnings)).sorted(), id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) } }
            }
        }.accessibilityElement(children: .combine)
    }
}

struct NumericField: View {
    let title: String
    @Binding var text: String
    var body: some View { TextField(title, text: $text).keyboardType(.decimalPad).accessibilityLabel(title) }
}

struct UnitPicker: View {
    @Binding var unit: MeasureUnit
    var body: some View { Picker("Unit", selection: $unit) { ForEach(MeasureUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) } } }
}

struct MealRow: View {
    @Environment(AppStore.self) private var store
    let meal: ScheduledMeal
    private var imageID: String? {
        if let id = meal.batchID, let batch = store.batch(id) { return batch.imageID ?? batch.recipeSnapshot?.imageID }
        return store.recipe(meal.recipeID)?.imageID
    }
    var body: some View {
        HStack(spacing: MealStyle.rowSpacing) {
            FoodImage(imageID: imageID, symbol: "fork.knife").frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: MealStyle.thumbnailRadius))
            VStack(alignment: .leading, spacing: 4) {
                Text(meal.name).font(.body.weight(.medium))
                Text("\(meal.time) · \(meal.timeZone) · \(Format.number(meal.servings)) servings").font(.caption).foregroundStyle(.secondary)
                Text(meal.status.rawValue).font(.caption).foregroundStyle(.secondary)
            }
        }.frame(minHeight: 52).accessibilityElement(children: .combine)
    }
}
