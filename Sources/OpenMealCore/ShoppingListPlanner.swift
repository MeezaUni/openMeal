import Foundation

public struct ShoppingForecast: Equatable, Sendable {
    public let from: String
    public let through: String
    public let mealCount: Int
    public let needs: [ShoppingNeed]
    public let replacedItemCount: Int
    fileprivate let ingredientIDs: Set<String>
    fileprivate let source: Data
}

public enum ShoppingListPlanner {
    /// Forecasts seven calendar days in the profile zone. Reservations never use stock.
    public static func preview(state: StoreState, now: Date = .now) throws -> ShoppingForecast {
        try PlanImporter.validateState(state)
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone=TimeZone(identifier:state.settings.timeZone)!
        let from=DateRules.dateString(now,timeZone:state.settings.timeZone)
        guard let end=calendar.date(byAdding:.day,value:6,to:now) else { throw DomainError("Could not calculate shopping dates") }
        let through=DateRules.dateString(end,timeZone:state.settings.timeZone)
        let eligiblePlans=Set(state.plans.filter { !$0.archived && (state.settings.activePlanID == nil || $0.id == state.settings.activePlanID) }.map(\.id))
        let meals=state.meals.filter { eligiblePlans.contains($0.planID) && $0.date >= from && $0.date <= through && ![.skipped,.consumed].contains($0.status) }
        let recipes=Set(meals.map(\.recipeID))
        let ingredients=Set(state.recipes.filter{recipes.contains($0.id)}.flatMap(\.ingredients).filter{!$0.optional}.map(\.ingredientID)).union(state.ingredients.filter{!$0.archived && $0.shoppingPreference?.minimumQuantity != nil}.map(\.id))
        return try ShoppingForecast(from:from,through:through,mealCount:meals.count,needs:PlanningEngine.shoppingNeeds(state:state,meals:meals,includePantryPreferences:true),replacedItemCount:state.shopping.filter{!$0.purchased && $0.ingredientID.map(ingredients.contains) == true}.count,ingredientIDs:ingredients,source:CoreJSON.encoder().encode(state))
    }

    /// Applies only the explicitly reviewed replacement. Other items and purchased
    /// rows are retained. A stale preview cannot overwrite later edits or purchases.
    public static func apply(state: inout StoreState, preview: ShoppingForecast) throws {
        guard try CoreJSON.encoder().encode(state) == preview.source else { throw DomainError("Stock, meals or the shopping list changed. Generate a fresh preview before replacing items.") }
        var next=state
        let existing=next.shopping.filter{!$0.purchased && $0.ingredientID.map(preview.ingredientIDs.contains) == true}
        next.shopping.removeAll{!$0.purchased && $0.ingredientID.map(preview.ingredientIDs.contains) == true}
        for need in preview.needs where need.shortage > 0 {
            let ingredient=state.ingredients.first{$0.id==need.ingredientID}
            var item=existing.first{$0.ingredientID==need.ingredientID} ?? ShoppingListItem(ingredientID:need.ingredientID,name:need.name,quantity:need.shortage,unit:need.unit,category:ingredient?.category ?? "Other")
            item.quantity=need.suggestedPurchase;item.unit=need.unit
            if item.store == nil { item.store = need.preferredStore }
            next.shopping.append(item)
        }
        try PlanImporter.validateState(next)
        state=next
    }
}
