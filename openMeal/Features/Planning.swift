import SwiftUI
import OpenMealCore

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var settings = false
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let today = Format.date(context.date, zone: store.state.settings.timeZone)
            let visiblePlans = Set(store.state.plans.filter { !$0.archived && (store.state.settings.activePlanID == nil || $0.id == store.state.settings.activePlanID) }.map(\.id))
            let visibleMealIDs = Set(store.state.meals.filter { visiblePlans.contains($0.planID) }.map(\.id))
            let meals = store.state.meals.filter { $0.date == today && visibleMealIDs.contains($0.id) }.sorted { $0.time < $1.time }
            List {
                Section(today) {
                    if let summary = try? StatisticsEngine.dailyNutrition(state: store.state, from: today, through: today, timeZone: store.state.settings.timeZone).first {
                        NutritionSummary(nutrition: summary.consumed, context: "Actual logged consumption")
                        DailyTargetProgress(date: today, consumed: summary.consumed.values, waterML: summary.waterML)
                    } else {
                        NutritionSummary(nutrition: .init())
                        DailyTargetProgress(date: today, consumed: .init(), waterML: 0)
                    }
                    ForEach(store.state.timers.filter { !$0.cancelled && $0.remaining(at: context.date) > 0 }) { timer in HStack { Image(systemName: "timer"); Text(timer.title); Spacer(); Text(Format.duration(Int(timer.remaining(at: context.date).rounded(.up)))).monospacedDigit() } }
                }
                Section("Meals") { ForEach(meals) { meal in NavigationLink { MealDetail(id: meal.id) } label: { MealRow(meal: meal) } }; if meals.isEmpty { Text("No meals scheduled for today.").foregroundStyle(.secondary); NavigationLink("Plan a meal", destination: PlanView()) } }
                let tasks = PreparationTasks.ordered(store.state.tasks.filter { $0.date <= today && ($0.planID.map(visiblePlans.contains) ?? $0.mealID.map(visibleMealIDs.contains) ?? true) })
                if !tasks.isEmpty { Section("Preparation & defrosting") { ForEach(tasks) { task in PreparationTaskRow(task: task) } } }
                let events = store.state.events.filter { $0.date == today }.sorted { $0.startTime < $1.startTime }
                if !events.isEmpty { Section("Your schedule") { ForEach(events) { event in VStack(alignment: .leading) { Text(event.title); Text("\(event.startTime)–\(event.endTime) · \(event.type)").font(.caption).foregroundStyle(.secondary) } } } }
                let expiring = store.state.lots.filter { InventoryStock.hasStock($0) && ($0.expiryDate.map { $0 <= Format.date(context.date.addingTimeInterval(3 * 86400), zone: store.state.settings.timeZone) } ?? false) }
                if !expiring.isEmpty { Section("Use soon") { ForEach(expiring) { lot in NavigationLink { LotDetail(id: lot.id) } label: { Label("\(store.ingredient(lot.ingredientID)?.name ?? "Ingredient") · \(lot.expiryDate ?? "")", systemImage: "clock.badge.exclamationmark") } } } }
                if let needs = try? PlanningEngine.shoppingNeeds(state: store.state, meals: meals), !needs.isEmpty { Section("Ingredient shortages") { ForEach(needs) { need in Text("\(need.name): \(Format.number(need.shortage)) \(need.unit.rawValue)") }; NavigationLink("Open shopping", destination: ShoppingView()) } }
            }
        }.navigationTitle("Today").toolbar { Button("Settings", systemImage: "gearshape") { settings = true } }.sheet(isPresented: $settings) { NavigationStack { SettingsView() } }
    }
}

struct DailyTargetProgress: View {
    @Environment(AppStore.self) private var store
    let date: String
    let consumed: NutritionValues
    let waterML: Decimal
    private var target: NutritionTarget {
        let plan = store.state.plans.first { $0.id == store.state.settings.activePlanID }
        return plan?.targets.first(where: { $0.date == date }) ?? plan?.targets.first(where: { $0.date == nil }) ?? store.state.settings.targets
    }
    var body: some View {
        VStack(spacing: 12) {
            targetRow("Calories", amount: consumed.calories, target: target.values.calories, unit: "kcal")
            targetRow("Protein", amount: consumed.protein, target: target.values.protein, unit: "g")
            targetRow("Carbohydrates", amount: consumed.carbohydrates, target: target.values.carbohydrates, unit: "g")
            targetRow("Fat", amount: consumed.fat, target: target.values.fat, unit: "g")
            targetRow("Fiber", amount: consumed.fiber, target: target.values.fiber, unit: "g")
            targetRow("Water", amount: waterML, target: target.waterML, unit: "ml")
        }
    }
    @ViewBuilder private func targetRow(_ name: String, amount: Decimal?, target: Decimal?, unit: String) -> some View {
        if let target, target > 0 {
            VStack(alignment: .leading, spacing: 4) {
                LabeledContent(name, value: "\(Format.number(amount)) / \(Format.number(target)) \(unit)").font(.subheadline)
                if let amount { ProgressView(value: max(0, min(1, Format.double(amount / target)))).accessibilityLabel("\(name) target progress"); Text("\(Format.number(max(0, target - amount))) \(unit) remaining").font(.caption).foregroundStyle(.secondary) }
            }.accessibilityElement(children: .combine)
        } else if name == "Water" { LabeledContent("Water", value: "\(Format.number(amount)) ml") }
    }
}

struct PlanView: View {
    @Environment(AppStore.self) private var store
    @State private var requirement: BatchRequirement?
    @State private var date = Date()
    @State private var addMeal = false
    @State private var addEvent = false
    @State private var addTask = false
    @State private var files = false
    var body: some View {
        let day = Format.date(date, zone: store.state.settings.timeZone)
        let visiblePlans = Set(store.state.plans.filter { !$0.archived && (store.state.settings.activePlanID == nil || $0.id == store.state.settings.activePlanID) }.map(\.id))
        let visibleMeals = store.state.meals.filter { visiblePlans.contains($0.planID) }
        let visibleMealIDs = Set(visibleMeals.map(\.id))
        let dayMeals = visibleMeals.filter { $0.date == day }
        let canDuplicateDay = dayMeals.allSatisfy { MealDuplicationDraft.isAllowed(meal: $0, recipe: store.recipe($0.recipeID)) }
        List {
            Section {
                DatePicker("Date", selection: $date, displayedComponents: .date).datePickerStyle(.graphical).environment(\.timeZone, TimeZone(identifier: store.state.settings.timeZone) ?? .current)
                NavigationLink("Recipes", destination: RecipeList())
                Button("Import & export", systemImage: "square.and.arrow.up.on.square") { files = true }
            }
            Section("Meals · \(day)") {
                ForEach(dayMeals.sorted { $0.time < $1.time }) { meal in NavigationLink { MealDetail(id: meal.id) } label: { MealRow(meal: meal) } }
                Button("Add meal", systemImage: "plus") { addMeal = true }
                Button("Duplicate this day to tomorrow", systemImage: "doc.on.doc") { store.commit { state in
                    var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: state.settings.timeZone) ?? .current
                    guard let nextDay = calendar.date(byAdding: .day, value: 1, to: date) else { throw DomainError("Could not calculate the next calendar day.") }
                    let tomorrow = Format.date(nextDay, zone: state.settings.timeZone)
                    for source in dayMeals { var copy = source; copy.id = UUID().uuidString; copy.date = tomorrow; copy.status = .planned; copy.batchID = nil
                        if let p = state.plans.firstIndex(where: { $0.id == copy.planID }) { state.plans[p].endDate = max(state.plans[p].endDate, tomorrow) }; state.meals.append(copy)
                    }
                } }.disabled(dayMeals.isEmpty || !canDuplicateDay)
                if !canDuplicateDay { Text("Named portions are allocated to these dated meals. Create/revise allocations before duplicating.").font(.footnote).foregroundStyle(.secondary) }
            }
            Section("Batch preparation") {
                ForEach(store.state.batchRequirements.filter { requirement in requirement.mealIDs.contains(where: visibleMealIDs.contains) && !store.state.batches.contains(where: { $0.requirementID == requirement.id }) }) { requirement in
                    Button { self.requirement = requirement } label: { VStack(alignment: .leading) { Text(store.recipe(requirement.recipeID)?.name ?? "Batch"); Text("Prepare \(Format.number(requirement.servings)) portions for \(requirement.mealIDs.count) meals").font(.caption).foregroundStyle(.secondary) } }
                }
            }
            Section("Events") { ForEach(store.state.events.filter { $0.date == day }) { event in VStack(alignment: .leading) { Text(event.title); Text("\(event.startTime)–\(event.endTime) · \(event.timeZone)").font(.caption).foregroundStyle(.secondary) }.swipeActions { Button("Delete", role: .destructive) { store.commit { $0.events.removeAll { $0.id == event.id } } } } }; Button("Add event", systemImage: "calendar.badge.plus") { addEvent = true } }
            Section("Preparation tasks") { ForEach(PreparationTasks.ordered(store.state.tasks.filter { $0.date == day && ($0.planID.map(visiblePlans.contains) ?? $0.mealID.map(visibleMealIDs.contains) ?? true) })) { task in PreparationTaskRow(task: task) }; Button("Add preparation or defrosting", systemImage: "snowflake") { addTask = true } }
            Section("Plans") { ForEach(store.state.plans) { PlanListRow(plan: $0) } }
        }.navigationTitle("Plan")
            .fullScreenCover(item: $requirement) { requirement in if let recipe = store.recipe(requirement.recipeID) { CookingView(recipe: recipe, mealID: nil, requestedServings: requirement.servings, requirementID: requirement.id) } }
            .sheet(isPresented: $addMeal) { MealEditor(initialDate: date) }
            .sheet(isPresented: $addEvent) { ScheduleEditor(date: date, isTask: false) }
            .sheet(isPresented: $addTask) { ScheduleEditor(date: date, isTask: true) }
            .sheet(isPresented: $files) { NavigationStack { DocumentsView() } }
    }
}

private struct PlanListRow: View {
    @Environment(AppStore.self) private var store
    let plan: MealPlan
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.name)
                Text("\(plan.startDate)–\(plan.endDate) · r\(plan.revision)\(plan.archived ? " · Archived" : "")").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Menu {
                Button("Activate") { store.commit { state in
                    guard let index = state.plans.firstIndex(where: { $0.id == plan.id }) else { throw DomainError("Plan no longer exists.") }
                    state.plans[index].archived = false; state.settings.activePlanID = plan.id
                } }
                Button(plan.archived ? "Unarchive" : "Archive") { store.commit { state in
                    guard let index = state.plans.firstIndex(where: { $0.id == plan.id }) else { throw DomainError("Plan no longer exists.") }
                    state.plans[index].archived.toggle()
                    if state.plans[index].archived && state.settings.activePlanID == plan.id { state.settings.activePlanID = nil }
                } }
            } label: { Image(systemName: store.state.settings.activePlanID == plan.id ? "checkmark.circle.fill" : "ellipsis.circle").frame(minWidth: 44, minHeight: 44) }.accessibilityLabel("Actions for \(plan.name)")
        }
    }
}

struct MealEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var recipeID: String = ""
    var initialDate: Date = .now
    var existing: ScheduledMeal? = nil
    @State private var selectedRecipe = ""
    @State private var name = ""
    @State private var servings = "1"
    @State private var type = "Meal"
    @State private var zone = ""
    @State private var notes = ""
    @State private var scheduled = Date()
    @State private var initialized = false
    var body: some View {
        SheetFrame(title: existing == nil ? "Schedule meal" : "Edit meal", save: save) {
            Form {
                Picker("Recipe", selection: $selectedRecipe) { Text("Choose recipe").tag(""); ForEach(store.state.recipes.filter { !$0.archived }) { Text($0.name).tag($0.id) } }
                TextField("Meal name", text: $name); DatePicker("Date & time", selection: $scheduled); TextField("Time zone", text: $zone).autocorrectionDisabled(); TextField("Meal type", text: $type); NumericField(title: "Servings", text: $servings); TextField("Notes", text: $notes, axis: .vertical)
                Text("Date and time are anchored to the selected IANA time zone. Travel does not move the scheduled instant.").font(.footnote).foregroundStyle(.secondary)
            }.environment(\.timeZone, TimeZone(identifier: zone) ?? .current)
        }.onAppear {
            guard !initialized else { return }; initialized = true; selectedRecipe = existing?.recipeID ?? recipeID; zone = existing?.timeZone ?? store.state.settings.timeZone; name = existing?.name ?? store.recipe(recipeID)?.name ?? ""; servings = Format.input(existing?.servings ?? 1); type = existing?.type ?? "Meal"; notes = existing?.notes ?? ""; scheduled = existing.flatMap { try? DateRules.instant(date: $0.date, time: $0.time, timeZone: $0.timeZone) } ?? initialDate
        }.onChange(of: selectedRecipe) { _, id in if name.isEmpty { name = store.recipe(id)?.name ?? "" } }
    }
    private func save() {
        if store.commit({ state in
            guard state.recipes.contains(where: { $0.id == selectedRecipe }) else { throw DomainError("Choose a recipe.") }
            let day = Format.date(scheduled, zone: zone); let time = Format.time(scheduled, zone: zone)
            _ = try DateRules.instant(date: day, time: time, timeZone: zone)
            let planID: String
            if let existing { planID = existing.planID }
            else if let index = state.plans.firstIndex(where: { $0.id == "manual-plan" }) { planID = state.plans[index].id; state.plans[index].startDate = min(state.plans[index].startDate, day); state.plans[index].endDate = max(state.plans[index].endDate, day) }
            else { planID = "manual-plan"; state.plans.append(.init(id: planID, name: "Manual plan", startDate: day, endDate: day, timeZone: zone)) }
            let meal = try ScheduledMeal(id: existing?.id ?? UUID().uuidString, planID: planID, recipeID: selectedRecipe, name: Format.nonempty(name, field: "Name"), date: day, time: time, timeZone: zone, type: type, servings: Format.decimal(servings), status: existing == nil ? .planned : .rescheduled, notes: notes)
            if let existing, let index = state.meals.firstIndex(where: { $0.id == existing.id }) {
                guard state.meals[index].batchID == nil, !state.consumptions.contains(where: { $0.mealID == existing.id && !$0.reversed }) else { throw DomainError("Prepared meals preserve their history.") }
                state.meals[index] = meal
            } else { state.meals.append(meal) }
            if let p = state.plans.firstIndex(where: { $0.id == planID }) { state.plans[p].startDate = min(state.plans[p].startDate, day); state.plans[p].endDate = max(state.plans[p].endDate, day) }
        }) { dismiss() }
    }
}

struct ScheduleEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let date: Date
    let isTask: Bool
    @State private var title = ""
    @State private var kind = "Custom"
    @State private var notes = ""
    @State private var start = Date()
    @State private var end = Date().addingTimeInterval(3600)
    @State private var reminder = false
    var body: some View { SheetFrame(title: isTask ? "Preparation task" : "Schedule event", save: {
        if store.commit({ state in
            let name = try Format.nonempty(title, field: "Title"); let zone = state.settings.timeZone
            if isTask { state.tasks.append(.init(title: name, kind: kind, date: Format.date(start, zone: zone), time: Format.time(start, zone: zone), timeZone: zone, notes: notes)) }
            else { guard end > start, Format.date(start, zone: zone) == Format.date(end, zone: zone) else { throw DomainError("End time must follow start on the same date. Split overnight events into two entries.") }; state.events.append(.init(title: name, type: kind, date: Format.date(start, zone: zone), startTime: Format.time(start, zone: zone), endTime: Format.time(end, zone: zone), timeZone: zone, reminderMinutes: reminder ? 15 : nil, notes: notes)) }
        }) { dismiss() }
    }) { Form { TextField("Title", text: $title); Picker("Type", selection: $kind) { ForEach(isTask ? ["prepare", "marinate", "defrost"] : ["Custom", "Gym", "Exam", "College", "Travel", "Appointment", "Recovery"], id: \.self) { Text($0).tag($0) } }; DatePicker("Start", selection: $start); if !isTask { DatePicker("End", selection: $end); Toggle("15 minute reminder", isOn: $reminder) }; TextField("Notes", text: $notes, axis: .vertical) }.environment(\.timeZone, TimeZone(identifier: store.state.settings.timeZone) ?? .current) }.onAppear { start = date; end = date.addingTimeInterval(3600); kind = isTask ? "prepare" : "Custom" } }
}

struct MealDetail: View {
    @Environment(AppStore.self) private var store
    let id: String
    @State private var chooseBatch = false
    @State private var assignmentID = UUID().uuidString
    @State private var swapping = false
    @State private var edit = false
    @State private var cook = false
    @State private var cookingServings: Decimal? = nil
    var body: some View {
        if let meal = store.meal(id), let recipe = store.recipe(meal.recipeID) {
            List {
                MealRow(meal: meal)
                if let instant = try? DateRules.instant(date: meal.date, time: meal.time, timeZone: meal.timeZone) { LabeledContent("On this device", value: instant.formatted(date: .abbreviated, time: .shortened)) }
                if let batchID = meal.batchID {
                    NavigationLink("Prepared food & consumption") { BatchDetail(id: batchID) }
                    NavigationLink("Eat from another prepared container") { BatchList() }
                    let remaining = BatchPlanning.unpreparedServings(for: meal.id, state: store.state)
                    if remaining > 0 {
                        Button("Cook remaining planned portions", systemImage: "frying.pan") { cookingServings = remaining; cook = true }
                        Text("\(Format.input(remaining)) planned servings still need cooking.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                else if meal.status != .skipped { Button("Use prepared batch", systemImage: "takeoutbag.and.cup.and.straw") { chooseBatch = true }; Button("Start cooking", systemImage: "frying.pan") { cook = true }; Button("Skip meal") { var updated = meal; updated.status = .skipped; store.updateMeal(updated) } }
                if meal.status == .skipped { Button("Restore planned meal") { var updated = meal; updated.status = .planned; store.updateMeal(updated) } }
                if let historicalBatch = meal.batchID.flatMap({ store.batch($0) }), let historical = historicalBatch.recipeSnapshot {
                    NavigationLink("Recipe used for this preparation") { RecipeDetail(id: historical.id, snapshot: historical, savedNutrition: historicalBatch.nutrition, savedServings: historicalBatch.originalPortions) }
                } else { NavigationLink("Recipe & instructions") { RecipeDetail(id: recipe.id) } }
                if let needs = try? PlanningEngine.shoppingNeeds(state: store.state, meals: [meal]) { Section("Shortages") { ForEach(needs) { need in Text("\(need.name): \(Format.number(need.shortage)) \(need.unit.rawValue)") } } }
                Section {
                    let canDuplicate = MealDuplicationDraft.isAllowed(meal: meal, recipe: recipe)
                    Button("Duplicate meal") { store.commit { state in var copy = meal; copy.id = UUID().uuidString; copy.status = .planned; copy.batchID = nil; state.meals.append(copy) } }.disabled(!canDuplicate)
                    if !canDuplicate { Text("Named portions are allocated to these dated meals. Create/revise allocations before duplicating.").font(.footnote).foregroundStyle(.secondary) }
                    if meal.batchID == nil && (meal.status == .planned || meal.status == .rescheduled) { Button("Swap recipe & portions with another meal") { swapping = true } }
                }
            }.navigationTitle(meal.name).toolbar { if meal.batchID == nil { Button("Edit / reschedule") { edit = true } } }
                .sheet(isPresented: $chooseBatch) {
                    NavigationStack {
                        List { ForEach(store.state.batches.filter { $0.recipeSnapshot?.id == recipe.id && $0.remainingPortions > 0 && $0.status == "available" }) { batch in
                            Button { if store.commit({ try InventoryEngine.assignBatch(state: &$0, batchID: batch.id, mealID: id, operationID: assignmentID) }) { chooseBatch = false } } label: { VStack(alignment: .leading) { Text(batch.name); Text("\(Format.number(batch.remainingPortions)) portions · \(batch.storage)").font(.caption) } }
                        } }.navigationTitle("Use prepared batch").toolbar { Button("Cancel") { chooseBatch = false } }
                    }
                }
                .sheet(isPresented: $edit) { MealEditor(existing: meal) }
                .sheet(isPresented: $swapping) { SwapMealSheet(sourceID: id) }
                .fullScreenCover(isPresented: $cook) { CookingView(recipe: recipe, mealID: id, requestedServings: cookingServings) }
        }
    }
}

struct SwapMealSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let sourceID: String
    var body: some View {
        NavigationStack {
            List {
                Text("Swap recipes and servings while keeping each meal's date, time and schedule notes.").font(.subheadline).foregroundStyle(.secondary)
                ForEach(store.state.meals.filter { $0.id != sourceID && $0.batchID == nil && ($0.status == .planned || $0.status == .rescheduled) }) { destination in
                    Button {
                        if store.commit({ state in
                            guard let a = state.meals.firstIndex(where: { $0.id == sourceID }), let b = state.meals.firstIndex(where: { $0.id == destination.id }) else { throw DomainError("A meal no longer exists.") }
                            let first = state.meals[a], second = state.meals[b]
                            guard first.batchID == nil, second.batchID == nil, !state.consumptions.contains(where: { !$0.reversed && ($0.mealID == first.id || $0.mealID == second.id) }) else { throw DomainError("Prepared or consumed meals cannot be swapped.") }
                            state.meals[a].recipeID = second.recipeID; state.meals[a].name = second.name; state.meals[a].servings = second.servings
                            state.meals[b].recipeID = first.recipeID; state.meals[b].name = first.name; state.meals[b].servings = first.servings
                        }) { dismiss() }
                    } label: { VStack(alignment: .leading) { Text(destination.name); Text("\(destination.date) · \(destination.time) · \(destination.timeZone)").font(.caption).foregroundStyle(.secondary) } }
                }
            }.navigationTitle("Swap meal").toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

enum MealDuplicationDraft {
    static func isAllowed(meal: ScheduledMeal, recipe: Recipe?) -> Bool {
        (meal.portionIDs ?? []).isEmpty && !(recipe?.batchInputs ?? []).contains { $0.requirementID != nil }
    }
}
