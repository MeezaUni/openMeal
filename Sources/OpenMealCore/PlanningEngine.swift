import Foundation

public enum DateRules {
    public static func validateDate(_ value: String) throws {
        let f=DateFormatter(); f.locale=Locale(identifier:"en_US_POSIX"); f.calendar=Calendar(identifier:.gregorian); f.timeZone=TimeZone(secondsFromGMT:0); f.dateFormat="yyyy-MM-dd"; f.isLenient=false
        guard value.count==10, let d=f.date(from:value), f.string(from:d)==value else { throw DomainError("Invalid calendar date: \(value). Use YYYY-MM-DD.") }
    }
    public static func instant(date: String, time: String, timeZone: String) throws -> Date {
        try validateDate(date)
        guard let zone=TimeZone(identifier:timeZone) else { throw DomainError("Unknown time zone: \(timeZone).") }
        let parts=time.split(separator:":",omittingEmptySubsequences:false)
        guard parts.count==2,parts.allSatisfy({$0.count==2}),let h=Int(parts[0]),let m=Int(parts[1]),(0...23).contains(h),(0...59).contains(m) else { throw DomainError("Invalid time: \(time). Use HH:mm.") }
        let ymd=date.split(separator:"-").compactMap{Int($0)}
        var c=Calendar(identifier:.gregorian); c.timeZone=zone
        guard let base=c.date(from:DateComponents(year:ymd[0],month:ymd[1],day:ymd[2],hour:0)) else { throw DomainError("Invalid date in \(timeZone).") }
        guard let d=c.nextDate(after:base.addingTimeInterval(-1),matching:DateComponents(hour:h,minute:m,second:0),matchingPolicy:.strict,repeatedTimePolicy:.first,direction:.forward), dateString(d,timeZone:timeZone)==date else { throw DomainError("Time \(date) \(time) does not exist in \(timeZone).") }
        return d
    }
    public static func dateString(_ date: Date, timeZone: String) -> String {
        let f=DateFormatter(); f.locale=Locale(identifier:"en_US_POSIX"); f.calendar=Calendar(identifier:.gregorian); f.timeZone=TimeZone(identifier:timeZone) ?? TimeZone(secondsFromGMT:0); f.dateFormat="yyyy-MM-dd"; return f.string(from:date)
    }
}

public struct CookingTimer: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var deadline: Date?
    public var pausedRemaining: TimeInterval
    public var cancelled: Bool
    public init(id: String = UUID().uuidString, title: String, duration: TimeInterval, now: Date = .now) {
        self.id=id; self.title=title; self.pausedRemaining=duration.isFinite ? max(0,duration) : 0; self.deadline=now.addingTimeInterval(self.pausedRemaining); self.cancelled=false
    }
    public func remaining(at now: Date = .now) -> TimeInterval { cancelled ? 0 : max(0,deadline.map{$0.timeIntervalSince(now)} ?? pausedRemaining) }
    public mutating func pause(at now: Date = .now) { pausedRemaining=remaining(at:now); deadline=nil }
    public mutating func resume(at now: Date = .now) { guard !cancelled,deadline==nil else{return}; deadline=now.addingTimeInterval(pausedRemaining) }
    public mutating func cancel() { cancelled=true; deadline=nil; pausedRemaining=0 }
}

public struct ShoppingNeed: Codable, Equatable, Identifiable, Sendable {
    public var id: String { ingredientID }
    public var ingredientID: String
    public var name: String
    public var required: Decimal
    public var available: Decimal
    public var shortage: Decimal
    public var suggestedPurchase: Decimal
    public var unit: MeasureUnit
    public var warnings: [String]
    public var preferredStore: String?
    public var estimatedPrice: Decimal?
    public var currency: String?
    public init(ingredientID: String, name: String, required: Decimal, available: Decimal, shortage: Decimal, suggestedPurchase: Decimal? = nil, unit: MeasureUnit, warnings: [String] = []) { self.ingredientID=ingredientID; self.name=name; self.required=required; self.available=available; self.shortage=shortage; self.suggestedPurchase=suggestedPurchase ?? shortage; self.unit=unit; self.warnings=warnings }
}

public enum PlanningEngine {
    public static func shoppingNeeds(state: StoreState, meals: [ScheduledMeal], includePantryPreferences: Bool = false) throws -> [ShoppingNeed] {
        var required=[String:Decimal](), latest=[String:String](), warnings=[String:[String]]()
        var unverifiedEdible = Set<String>()
        guard Set(state.batches.map(\.id)).count==state.batches.count else { throw DomainError("Duplicate prepared-batch IDs.") }
        var portionPool=Dictionary(uniqueKeysWithValues:state.batches.map{($0.id,$0.remainingPortions)})
        func requireRecipe(_ recipe: Recipe, portions: Decimal, meal: ScheduledMeal, visiting: Set<String>) throws {
            guard !visiting.contains(recipe.id) else { throw DomainError("Recipe batch input cycle") }
            var visited = visiting; visited.insert(recipe.id)
            for line in recipe.ingredients where !line.optional {
                guard let ingredient = state.ingredients.first(where: { $0.id == line.ingredientID }) else { throw DomainError("Missing ingredient in recipe") }
                let amount = try UnitConverter.convert(line.quantity * portions / recipe.servings, from: line.unit, to: ingredient.defaultUnit, ingredient: ingredient)
                required[ingredient.id,default:0] += amount
                latest[ingredient.id] = max(latest[ingredient.id] ?? meal.date, meal.date)
                if line.requiresStockMeasurement == true { unverifiedEdible.insert(ingredient.id) }
            }
            for input in recipe.batchInputs ?? [] {
                guard let source = state.recipes.first(where: { $0.id == input.recipeID }) else { throw DomainError("Missing marinade recipe") }
                var needed = input.portions * portions / recipe.servings
                let candidates = state.batches.filter { batch in
                    batch.effectiveStage == .rawMarinated && batch.status == "available" && batch.recipeSnapshot?.id == source.id &&
                    (input.requirementID == nil || BatchPlanning.requirementID(of: batch, in: state) == input.requirementID) &&
                    (batch.assignedMealID == nil || batch.assignedMealID == meal.id) &&
                    (meal.portionIDs?.isEmpty != false || batch.portionID.map { meal.portionIDs!.contains($0) } == true)
                }.sorted { ($0.useByDate ?? "9999-12-31",$0.id) < ($1.useByDate ?? "9999-12-31",$1.id) }
                for batch in candidates where needed > 0 {
                    if let expiry = batch.useByDate, expiry < meal.date { continue }
                    let used = min(needed, portionPool[batch.id] ?? 0)
                    needed -= used; portionPool[batch.id,default:0] -= used
                }
                if needed > 0 { try requireRecipe(source, portions: needed, meal: meal, visiting: visited) }
            }
        }
        var dated: [(meal: ScheduledMeal, instant: Date)] = []
        for meal in meals { dated.append((meal,try DateRules.instant(date:meal.date,time:meal.time,timeZone:meal.timeZone))) }
        let sorted=dated.sorted { lhs,rhs in lhs.instant == rhs.instant ? lhs.meal.id < rhs.meal.id : lhs.instant < rhs.instant }
        for (meal,_) in sorted where meal.status != .consumed && meal.status != .skipped {
            guard let recipe=state.recipes.first(where:{$0.id==meal.recipeID}) else { throw DomainError("Missing recipe for \(meal.name).") }
            guard recipe.servings>0, meal.servings>0 else { throw DomainError("Recipe and meal servings must be positive.") }
            let eaten=state.consumptions.filter{!$0.reversed && $0.mealID==meal.id}.reduce(Decimal(0)){$0+$1.portions}
            var portions=max(0,meal.servings-eaten)
            let candidates=state.batches.filter { batch in
                batch.status=="available" && batch.effectiveStage == .readyToEat && (batch.id==meal.batchID || batch.recipeSnapshot?.id==meal.recipeID) && batch.remainingPortions>0
            }.sorted { ($0.id == meal.batchID ? 0 : 1,$0.useByDate ?? "9999-12-31",$0.id) < ($1.id == meal.batchID ? 0 : 1,$1.useByDate ?? "9999-12-31",$1.id) }
            for batch in candidates where portions>0 {
                if let expiry=batch.useByDate,expiry<meal.date { continue } // Forecast only; no stock is discarded.
                let used=min(portions,portionPool[batch.id] ?? 0)
                portions-=used; portionPool[batch.id,default:0]-=used
            }
            if portions<=0 {continue}
            try requireRecipe(recipe, portions: portions, meal: meal, visiting: [])
        }
        if includePantryPreferences {
            for ingredient in state.ingredients where !ingredient.archived {
                if let preference = ingredient.shoppingPreference, let reserve = preference.minimumQuantity {
                    required[ingredient.id,default:0] += try UnitConverter.convert(reserve,from:preference.unit,to:ingredient.defaultUnit,ingredient:ingredient)
                }
            }
        }
        return try required.keys.sorted().map { id in
            guard let ingredient=state.ingredients.first(where:{$0.id==id}) else { throw DomainError("Missing ingredient \(id).") }
            let stock = InventoryStock.summary(for: ingredient, lots: state.lots)
            let available = unverifiedEdible.contains(id) ? 0 : stock.knownQuantity
            if unverifiedEdible.contains(id) { warnings[id,default:[]].append("Edible yield is unverified: whole ingredient weight is not usable juice weight. Measure the whole stock used and edible yield separately.") }
            if stock.hasUnknownQuantity { warnings[id,default:[]].append("Unknown stock: weigh or reconcile before relying on it.") }
            if stock.hasEstimatedQuantity { warnings[id,default:[]].append("Available quantity includes estimated stock.") }
            for unit in stock.unconvertedUnits { warnings[id,default:[]].append("Stock in \(unit.rawValue) needs an explicit conversion to \(ingredient.defaultUnit.rawValue); it is not included in available quantity.") }
            for lot in state.lots where lot.ingredientID==id && InventoryStock.isKnownUsable(lot) {
                if let expiry=lot.expiryDate,expiry<(latest[id] ?? "") { warnings[id,default:[]].append("A lot expires before a selected meal; verify use-by dates. Stock has not been discarded.") }
            }
            let need=required[id] ?? 0
            var result = ShoppingNeed(ingredientID:id,name:ingredient.name,required:need,available:available,shortage:max(0,need-available),unit:ingredient.defaultUnit,warnings:Array(Set(warnings[id] ?? [])).sorted())
            if includePantryPreferences, let preference = ingredient.shoppingPreference {
                result.preferredStore = preference.preferredStore
                if let package = preference.packageQuantity {
                    let size = try UnitConverter.convert(package,from:preference.unit,to:ingredient.defaultUnit,ingredient:ingredient)
                    try DecimalRules.positive(size,"Purchase package size")
                    var count = result.shortage / size, rounded = Decimal(0)
                    NSDecimalRound(&rounded,&count,0,.up)
                    result.suggestedPurchase = rounded * size
                    if let price = preference.packagePrice { result.estimatedPrice = rounded * price; result.currency = preference.currency }
                }
            }
            return result
        }.sorted{$0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending}
    }
}

public struct PlannedReminder: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var title: String; public var body: String; public var fireDate: Date; public var route: String; public var category: String
    public init(id: String,title: String,body: String,fireDate: Date,route: String,category: String) { self.id=id; self.title=title; self.body=body; self.fireDate=fireDate; self.route=route; self.category=category }
}

public enum ReminderPlanner {
    public static func schedule(state: StoreState, now: Date = .now, limit: Int = 60) throws -> [PlannedReminder] {
        let settings=state.settings, enabled=Set(state.settings.reminderCategories)
        var reminders=[PlannedReminder]()
        func add(id:String,title:String,body:String,date:Date,route:String,category:String,zone:String) {
            guard enabled.contains(category),date>now else{return}
            var c=Calendar(identifier:.gregorian); c.timeZone=TimeZone(identifier:zone) ?? .current
            let hour=c.component(.hour,from:date),start=settings.quietStartHour,end=settings.quietEndHour
            let quiet=start==end ? false : start<end ? (hour>=start && hour<end) : (hour>=start || hour<end)
            guard !quiet else{return}
            reminders.append(PlannedReminder(id:"openmeal.\(id)",title:title,body:body,fireDate:date,route:route,category:category))
        }
        let active=state.settings.activePlanID
        let archived=Set(state.plans.filter(\.archived).map(\.id))
        for meal in state.meals where [.planned,.prepared,.preparing,.rescheduled,.partiallyConsumed].contains(meal.status) && !archived.contains(meal.planID) && (active==nil || meal.planID==active) {
            let fire=try DateRules.instant(date:meal.date,time:meal.time,timeZone:meal.timeZone).addingTimeInterval(-Double(settings.reminderLeadMinutes)*60)
            add(id:"meal.\(meal.id)",title:meal.name,body:"Open your meal plan",date:fire,route:"meal:\(meal.id)",category:"meal",zone:meal.timeZone)
        }
        for task in state.tasks where !task.completed {
            let planID=task.planID ?? state.meals.first(where:{$0.id == task.mealID})?.planID
            guard planID.map({!archived.contains($0) && (active==nil || $0==active)}) ?? true else { continue }
            let fire=try DateRules.instant(date:task.date,time:task.time,timeZone:task.timeZone).addingTimeInterval(-Double(settings.reminderLeadMinutes)*60)
            let batch = state.batches.first { $0.id == task.batchID || (task.portionID != nil && $0.portionID == task.portionID) }
            let details = [task.quantity.map { "\($0) \(task.unit?.rawValue ?? "portions")" }, batch.map { "Current storage: \($0.storage)" }, task.toStorage.map { "Transfer to \($0), covered, on the bottom shelf; never thaw on the counter." }, task.notes].compactMap { $0 }.joined(separator: " · ")
            add(id:"task.\(task.id)",title:task.title,body:details.isEmpty ? "Open task details" : details,date:fire,route:"task:\(task.id)",category:task.kind,zone:task.timeZone)
        }
        for lot in state.lots where InventoryStock.hasStock(lot) {
            if let expiry=lot.expiryDate {
                let fire=try DateRules.instant(date:expiry,time:"09:00",timeZone:settings.timeZone)
                let name=state.ingredients.first{$0.id==lot.ingredientID}?.name ?? "Ingredient"
                add(id:"expiry.\(lot.id)",title:"Check \(name)",body:"Recorded use-by date is today",date:fire,route:"lot:\(lot.id)",category:"expiry",zone:settings.timeZone)
            }
        }
        for event in state.events {
            if let lead=event.reminderMinutes {
                let fire=try DateRules.instant(date:event.date,time:event.startTime,timeZone:event.timeZone).addingTimeInterval(-Double(lead)*60)
                add(id:"event.\(event.id)",title:event.title,body:event.type,date:fire,route:"plan",category:"event",zone:event.timeZone)
            }
        }
        // Repeating utility reminders are expanded into dated items; a later foreground refresh rolls the window.
        var calendar=Calendar(identifier:.gregorian); calendar.timeZone=TimeZone(identifier:settings.timeZone) ?? .current
        for day in 0..<7 {
            guard let d=calendar.date(byAdding:.day,value:day,to:now) else{continue}
            let date=DateRules.dateString(d,timeZone:settings.timeZone)
            for (category,title,hours) in [("water","Log water",[10,14,18]),("shopping","Review shopping list",[17]),("measurement","Record a measurement",[8]),("reconcile","Reconcile your pantry",[18])] {
                if category=="reconcile" && calendar.component(.weekday,from:d) != 1 {continue}
                for hour in hours {
                    let time=String(format:"%02d:00",hour)
                    add(id:"\(category).\(date).\(hour)",title:title,body:"Optional reminder",date:try DateRules.instant(date:date,time:time,timeZone:settings.timeZone),route:category=="shopping" ? "shopping" : category=="reconcile" ? "pantry" : "log",category:category,zone:settings.timeZone)
                }
            }
        }
        let capacity=max(0,min(60,limit))
        // Cooking alarms are explicitly started and must not be displaced by the rolling meal window.
        // They bypass quiet hours, but their category still requires the user's opt-in.
        let timers: [PlannedReminder] = enabled.contains("timer") ? state.timers.compactMap { timer in
            guard !timer.cancelled,let deadline=timer.deadline,deadline>now else{return nil}
            return PlannedReminder(id:"openmeal.timer.\(timer.id)",title:timer.title,body:"Cooking timer finished",fireDate:deadline,route:"timers",category:"timer")
        }.sorted{$0.fireDate == $1.fireDate ? $0.id<$1.id : $0.fireDate<$1.fireDate} : []
        let reserved=Array(timers.prefix(capacity))
        let rolling=reminders.sorted{$0.fireDate == $1.fireDate ? $0.id<$1.id : $0.fireDate<$1.fireDate}
        return (reserved+Array(rolling.prefix(capacity-reserved.count))).sorted{$0.fireDate == $1.fireDate ? $0.id<$1.id : $0.fireDate<$1.fireDate}
    }
}

public struct DailyNutrition: Codable, Equatable, Identifiable, Sendable {
    public var id: String {date}
    public var date: String
    public var consumed: NutritionEstimate
    public var planned: NutritionEstimate
    public var waterML: Decimal
}

public enum StatisticsEngine {
    public static func dailyNutrition(state: StoreState,from: String,through: String,timeZone: String) throws -> [DailyNutrition] {
        try DateRules.validateDate(from); try DateRules.validateDate(through)
        guard from<=through,TimeZone(identifier:timeZone) != nil else{throw DomainError("Invalid statistics date range or time zone.")}
        var actual=[String:[NutritionEstimate]](),planned=[String:[NutritionEstimate]](),water=[String:Decimal]()
        for log in state.consumptions where !log.reversed {
            let date=DateRules.dateString(log.timestamp,timeZone:timeZone)
            if date>=from && date<=through {actual[date,default:[]].append(log.nutrition)}
        }
        for meal in state.meals where meal.status != .skipped && (state.settings.activePlanID==nil || meal.planID==state.settings.activePlanID) {
            let instant=try DateRules.instant(date:meal.date,time:meal.time,timeZone:meal.timeZone)
            let date=DateRules.dateString(instant,timeZone:timeZone)
            if date>=from && date<=through,let recipe=state.recipes.first(where:{$0.id==meal.recipeID}),recipe.servings>0 {
                let estimate = try NutritionEngine.estimate(recipe: recipe, recipes: state.recipes, ingredients: state.ingredients)
                planned[date,default:[]].append(NutritionEngine.scale(estimate,numerator:meal.servings,denominator:recipe.servings))
            }
        }
        for log in state.water {
            let date=DateRules.dateString(log.timestamp,timeZone:timeZone)
            if date>=from && date<=through {water[date,default:0]+=log.milliliters}
        }
        return Set(actual.keys).union(planned.keys).union(water.keys).sorted().map{date in DailyNutrition(date:date,consumed:sum(actual[date] ?? []),planned:sum(planned[date] ?? []),waterML:water[date] ?? 0)}
    }
    private static func sum(_ estimates:[NutritionEstimate])->NutritionEstimate {
        NutritionEngine.combine(estimates)
    }
}
