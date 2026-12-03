import SwiftUI
import Charts
import OpenMealCore

struct LogView: View {
    @Environment(AppStore.self) private var store
    @State private var form: LogKind?
    @State private var editingLog: ConsumptionLog?
    enum LogKind: String, Identifiable { case food, water, weight, waist; var id: String { rawValue } }
    var body: some View {
        List {
            Section("Quick log") {
                Button("Meal or snack", systemImage: "fork.knife") { form = .food }
                Button("Water", systemImage: "drop") { form = .water }
                Button("Body weight", systemImage: "scalemass") { form = .weight }
                Button("Waist", systemImage: "ruler") { form = .waist }
                NavigationLink("Eat prepared food", destination: BatchList())
            }
            Section("Recent food") {
                ForEach(store.state.consumptions.filter { !$0.reversed }.sorted {
                    let lhs = $0.effectiveDate(timeZone: store.state.settings.timeZone), rhs = $1.effectiveDate(timeZone: store.state.settings.timeZone)
                    return lhs == rhs ? $0.timestamp > $1.timestamp : lhs > rhs
                }) { log in
                    Button { editingLog = log } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(log.name).foregroundStyle(.primary)
                            Text("Eaten \(log.effectiveDate(timeZone: store.state.settings.timeZone))").font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("consumption-date-" + log.id)
                            NutritionSummary(nutrition: log.nutrition, context: "Actual logged consumption")
                            Text("Edit date eaten").font(.caption).foregroundStyle(.tint)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("consumption-log-" + log.id)
                        .swipeActions { Button("Undo", role: .destructive) { store.commit { try InventoryEngine.reverse(state: &$0, operationID: log.operationID, reversalID: UUID().uuidString) } }; Button("Edit date") { editingLog = log } }
                }
            }
            Section("Water") { ForEach(store.state.water.sorted { $0.timestamp > $1.timestamp }.prefix(15)) { log in LabeledContent("\(Format.number(log.milliliters)) ml", value: log.timestamp.formatted(date: .abbreviated, time: .shortened)).swipeActions { Button("Delete", role: .destructive) { store.commit { $0.water.removeAll { $0.id == log.id } } } } }
            }
            Section("Measurements") { ForEach(store.state.measurements.sorted { $0.date > $1.date }.prefix(20)) { measurement in LabeledContent("\(measurement.kind.capitalized) · \(measurement.date)", value: "\(Format.number(measurement.value)) \(measurement.unit)").swipeActions { Button("Delete", role: .destructive) { store.commit { $0.measurements.removeAll { $0.id == measurement.id } } } } }
        }}.navigationTitle("Log").sheet(item: $form) { kind in QuickLogEditor(kind: kind) }
            .sheet(item: $editingLog) { log in ConsumptionDateEditor(logID: log.id) }
    }
}

enum NativeConsumptionDateDraft {
    static func save(state: inout StoreState, logID: String, date: Date, timeZone: String, operationID: String) throws {
        try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: logID, date: Format.date(date, zone: timeZone), timeZone: timeZone, operationID: operationID)
    }
}

struct ConsumptionDateEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let logID: String
    @State private var date = Date.now
    @State private var initialized = false
    @State private var operationID = UUID().uuidString
    private var log: ConsumptionLog? { store.state.consumptions.first { $0.id == logID && !$0.reversed } }
    private var zone: String { log?.consumedTimeZone ?? store.state.settings.timeZone }
    var body: some View {
        SheetFrame(title: "Date eaten", save: save) {
            Form {
                if let log {
                    Section {
                        Text(log.name).font(.headline)
                        DatePicker("Date eaten", selection: $date, displayedComponents: .date).accessibilityIdentifier("edit-consumed-date")
                        Text("Selected date: \(Format.date(date, zone: zone))").font(.caption).accessibilityIdentifier("selected-consumed-date")
                        if let mealID = log.mealID, let meal = store.meal(mealID) {
                            Button("Use planned meal date (\(meal.date))") {
                                if let value = try? DateRules.instant(date: meal.date, time: "12:00", timeZone: zone) { date = value }
                            }.accessibilityIdentifier("use-planned-consumption-date")
                        }
                        Text("Time zone: \(zone)").font(.caption).foregroundStyle(.secondary)
                    }
                    Section("Recorded food") {
                        NutritionSummary(nutrition: log.nutrition, context: "Actual logged consumption")
                        LabeledContent("Entered", value: log.timestamp.formatted(date: .abbreviated, time: .shortened))
                        Text("Saving moves this food to the selected day's totals. The food amount and inventory stay the same. You can edit the date again later.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else { Text("This food log is no longer available.") }
            }.environment(\.timeZone, TimeZone(identifier: zone) ?? .current)
        }.onAppear {
            guard !initialized, let log else { return }; initialized = true
            date = (try? DateRules.instant(date: log.effectiveDate(timeZone: zone), time: "12:00", timeZone: zone)) ?? log.timestamp
        }
    }
    private func save() {
        if store.commit({ try NativeConsumptionDateDraft.save(state: &$0, logID: logID, date: date, timeZone: zone, operationID: operationID) }) { dismiss() }
    }
}

private struct SpendingSummary: View {
    let lots: [InventoryLot]
    var body: some View {
        let groups = Dictionary(grouping: lots, by: \.currency)
        if groups.isEmpty { Text("No dated purchases in this period.").foregroundStyle(.secondary) }
        ForEach(groups.keys.sorted(), id: \.self) { currency in
            let records = groups[currency] ?? []
            let prices = records.compactMap(\.price)
            let unknown = records.count - prices.count
            LabeledContent(unknown > 0 && !prices.isEmpty ? currency + " known subtotal" : currency, value: Format.number(prices.isEmpty ? nil : prices.reduce(0, +)))
            if unknown > 0 { Text("\(unknown) purchases have no recorded price").font(.caption).foregroundStyle(.secondary) }
        }
    }
}

struct QuickLogEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let kind: LogView.LogKind
    @State private var name = ""
    @State private var calories = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var amount = ""
    @State private var date = Date()
    @State private var id = UUID().uuidString
    var body: some View {
        SheetFrame(title: "Log \(kind.rawValue)", save: save) {
            Form {
                DatePicker("When", selection: $date)
                if kind == .food { TextField("Food name", text: $name); NumericField(title: "Calories (kcal)", text: $calories); NumericField(title: "Protein (g)", text: $protein); NumericField(title: "Carbohydrates (g)", text: $carbs); NumericField(title: "Fat (g)", text: $fat); Text("Enter nutrition for the amount actually eaten. Leave unknown values blank. External meals do not deduct pantry ingredients.").font(.footnote).foregroundStyle(.secondary) }
                else { NumericField(title: kind == .water ? "Water (ml)" : kind == .weight ? "Body weight (kg)" : "Waist (cm)", text: $amount) }
            }
        }
    }
    private func save() {
        if store.commit({ state in
            switch kind {
            case .food:
                guard !state.consumptions.contains(where: { $0.id == id }) else { return }
                let nutrition = try NutritionValues(calories: Format.optional(calories), protein: Format.optional(protein), carbohydrates: Format.optional(carbs), fat: Format.optional(fat))
                let log = try ConsumptionLog(id: id, operationID: id, timestamp: date, name: Format.nonempty(name, field: "Food name"), nutrition: .init(values: nutrition), external: true)
                try InventoryEngine.logExternal(state: &state, log: log, operationID: id)
            case .water: if !state.water.contains(where: { $0.id == id }) { state.water.append(try .init(id: id, timestamp: date, milliliters: Format.decimal(amount))) }
            case .weight, .waist: if !state.measurements.contains(where: { $0.id == id }) { state.measurements.append(try .init(id: id, date: Format.date(date, zone: state.settings.timeZone), kind: kind.rawValue, value: Format.decimal(amount), unit: kind == .weight ? "kg" : "cm")) }
            }
        }) { dismiss() }
    }
}

struct StatsView: View {
    @Environment(AppStore.self) private var store
    @State private var days = 7
    @State private var customRange = false
    @State private var startDate = Date.now.addingTimeInterval(-6 * 86400)
    @State private var endDate = Date.now
    var body: some View {
        let zone = store.state.settings.timeZone
        let from = Format.date(customRange ? startDate : Date.now.addingTimeInterval(-Double(days - 1) * 86400), zone: zone)
        let through = Format.date(customRange ? endDate : .now, zone: zone)
        let summaries = (try? StatisticsEngine.dailyNutrition(state: store.state, from: from, through: through, timeZone: zone)) ?? []
        let weight = store.state.measurements.filter { $0.kind == "weight" && $0.date >= from && $0.date <= through }.sorted { $0.date < $1.date }
        let waist = store.state.measurements.filter { $0.kind == "waist" && $0.date >= from && $0.date <= through }.sorted { $0.date < $1.date }
        List {
            Toggle("Custom date range", isOn: $customRange)
            if customRange { DatePicker("From", selection: $startDate, displayedComponents: .date); DatePicker("Through", selection: $endDate, displayedComponents: .date); if from > through { Text("End date must follow start date.").foregroundStyle(.red) } }
            else { Picker("Period", selection: $days) { Text("7 days").tag(7); Text("30 days").tag(30); Text("90 days").tag(90) }.pickerStyle(.segmented) }
            Section("Planned & consumed calories") {
                Chart {
                    ForEach(summaries, id: \.date) { day in
                        if let consumed = day.consumed.values.calories { BarMark(x: .value("Date", day.date), y: .value("Calories", Format.double(consumed))).foregroundStyle(by: .value("Series", "Consumed")) }
                        if let planned = day.planned.values.calories { PointMark(x: .value("Date", day.date), y: .value("Calories", Format.double(planned))).foregroundStyle(by: .value("Series", "Planned")) }
                    }
                }.frame(height: 200).accessibilityLabel("Calories by day. Bars show recorded consumption and points show planned nutrition.")
                Text("Missing nutrients and unlogged days are omitted, rather than assumed to be zero.").font(.caption).foregroundStyle(.secondary)
                NavigationLink("Correct a meal's eaten date") { LogView() }
            }
            Section("Body weight") {
                if weight.isEmpty { Text("No body weight records in this period.").foregroundStyle(.secondary) }
                else {
                    Chart {
                        ForEach(weight) { item in PointMark(x: .value("Date", item.date), y: .value("kg", Format.double(item.value))).foregroundStyle(by: .value("Series", "Recorded")) }
                        ForEach(MeasurementTrend.rolling(weight)) { item in LineMark(x: .value("Date", item.date), y: .value("kg", Format.double(item.value))).foregroundStyle(by: .value("Series", "7 measurement mean")) }
                    }.frame(height: 180).accessibilityLabel("Recorded weight points and rolling mean of up to seven recorded measurements")
                }
            }
            Section("Waist") {
                if waist.isEmpty { Text("No waist records in this period.").foregroundStyle(.secondary) }
                else { Chart(waist) { item in PointMark(x: .value("Date", item.date), y: .value("cm", Format.double(item.value))); LineMark(x: .value("Date", item.date), y: .value("cm", Format.double(item.value))) }.frame(height: 180).accessibilityLabel("Recorded waist circumference in centimetres") }
            }
            Section("Weekly averages") { WeeklyAverages(days: summaries, zone: zone) }
            Section("Daily records") { ForEach(summaries, id: \.date) { day in VStack(alignment: .leading) { Text(day.date).font(.headline); NutritionSummary(nutrition: day.consumed, context: "Actual logged consumption"); Text("Water \(Format.number(day.waterML)) ml").font(.caption) } } }
            Section("Spending") { SpendingSummary(lots: store.state.lots.filter { ($0.purchaseDate ?? "") >= from && ($0.purchaseDate ?? "") <= through }) }
            Section("Food removed") {
                ForEach(store.state.transactions.filter { transaction in
                    (transaction.kind == .waste || transaction.kind == .spoilage) && !store.state.receipts.contains(where: { $0.id == transaction.operationID && $0.reversedBy != nil }) && Format.date(transaction.timestamp, zone: zone) >= from && Format.date(transaction.timestamp, zone: zone) <= through
                }) { row in Text("\(row.reason) · \(Format.number(row.quantity)) \(row.unit.rawValue)") }
            }
        }.environment(\.timeZone, TimeZone(identifier: zone) ?? .current).navigationTitle("Stats")
    }
}

enum MeasurementTrend {
    static func rolling(_ records: [BodyMeasurement]) -> [BodyMeasurement] {
        records.enumerated().map { index, item in
            let window = records[max(0, index - 6)...index]
            return BodyMeasurement(id: "trend-" + item.id, date: item.date, kind: item.kind, value: window.reduce(0) { $0 + $1.value } / Decimal(window.count), unit: item.unit)
        }
    }
}
struct WeeklyAverages: View {
    let days: [DailyNutrition]
    let zone: String
    private func week(_ day: DailyNutrition) -> String {
        guard let date = try? DateRules.instant(date: day.date, time: "12:00", timeZone: zone) else { return day.date }
        var calendar = Calendar(identifier: .iso8601); calendar.timeZone = TimeZone(identifier: zone) ?? .current
        return "\(calendar.component(.yearForWeekOfYear, from: date))-W\(calendar.component(.weekOfYear, from: date))"
    }
    var body: some View {
        let weeks = Dictionary(grouping: days, by: week)
        ForEach(weeks.keys.sorted(), id: \.self) { key in
            let calories = (weeks[key] ?? []).compactMap { $0.consumed.values.calories }
            let protein = (weeks[key] ?? []).compactMap { $0.consumed.values.protein }
            VStack(alignment: .leading, spacing: 4) {
                Text(key).font(.headline)
                Text(calories.isEmpty ? "Calories: unknown" : "Calories: \(Format.number(calories.reduce(0, +) / Decimal(calories.count))) kcal/day · \(calories.count) known days")
                Text(protein.isEmpty ? "Protein: unknown" : "Protein: \(Format.number(protein.reduce(0, +) / Decimal(protein.count))) g/day · \(protein.count) known days")
            }.font(.subheadline)
        }
        Text("Averages use known recorded daily totals within the selected range. Unlogged days and incomplete nutrient totals are omitted.").font(.caption).foregroundStyle(.secondary)
    }
}
