import Foundation

public extension NutritionEngine {
    /// Planned fresh sides use the current recipe; assigned prepared components
    /// retain the nutritional snapshot captured when they were actually prepared.
    static func estimate(meal: ScheduledMeal, state: StoreState) throws -> NutritionEstimate {
        guard let recipe = state.recipes.first(where: { $0.id == meal.recipeID }) else { throw DomainError("Missing meal recipe") }
        try DecimalRules.positive(recipe.servings, "Recipe servings")
        var parts: [NutritionEstimate] = []
        if !recipe.ingredients.isEmpty {
            parts.append(scale(try estimate(recipe.ingredients, ingredients: state.ingredients), numerator: meal.servings, denominator: recipe.servings))
        }
        for input in recipe.batchInputs ?? [] {
            var needed = input.portions * meal.servings / recipe.servings
            let candidates = state.batches.filter { batch in
                batch.effectiveStage == .rawMarinated && batch.recipeSnapshot?.id == input.recipeID &&
                batch.portionID != nil && (batch.assignedMealID == meal.id || (batch.assignedMealID == nil && (meal.portionIDs?.contains(batch.portionID!) ?? false))) &&
                (meal.portionIDs?.contains(batch.portionID!) ?? true) &&
                (input.requirementID == nil || BatchPlanning.requirementID(of: batch, in: state) == input.requirementID)
            }.sorted { $0.id < $1.id }
            for batch in candidates where needed > 0 {
                let used = min(needed, batch.originalPortions)
                parts.append(scale(batch.nutrition, numerator: used, denominator: batch.originalPortions)); needed -= used
            }
            if needed > 0 {
                guard let source = state.recipes.first(where: { $0.id == input.recipeID }) else { throw DomainError("Missing prepared component recipe") }
                parts.append(scale(try estimate(recipe: source, recipes: state.recipes, ingredients: state.ingredients), numerator: needed, denominator: source.servings))
            }
        }
        return parts.isEmpty ? .init(warnings: ["No ingredient nutrition is available"]) : combine(parts)
    }
}
