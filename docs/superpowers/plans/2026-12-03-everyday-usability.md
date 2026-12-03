# Everyday usability implementation plan

> **For agentic workers:** Use subagent-driven-development for disjoint history/date and meal-navigation views; root integrates cooking/pantry and validation.

**Goal:** Let the user cook, record eating and correct a date without understanding inventory internals.
**Architecture:** Reuse atomic OpenMealCore operations. Add shared native presentation/date/eating components; reorganize existing SwiftUI views. No store changes.
**Tech Stack:** Swift6, SwiftUI/SwiftData, iOS18+, existing Foundation core and Xcode26.2 CI.
**Spec:** docs/superpowers/specs/2026-12-03-everyday-usability-design.md

## Constraints and review focus
- Preserve all existing records, identities, photos and quantities. No automatic food mutations on opening.
- Stable operation IDs and save-before-publish, cancellation and save failure retain data.
- Past dates use the profile/stored IANA zone, calendar arithmetic supports DST; calendar navigation is read only.
- Partly eaten food defaults to the smaller outstanding meal amount/available batch amount. Raw marinated food cannot be logged as eaten.
- Explicit Change date actions must work independently of nutrition disclosure/Undo; buttons in Form rows use independent borderless targets.
- Missing nutrient data is never zero. Compact summaries keep partial/estimated qualifiers and full details.

## 1 History/date/consumption components
Files: new openMeal/DesignSystem/EverydayUI.swift and openMeal/Features/MealConsumption.swift; modify LoggingStats.swift; new native presentation/consumption tests; update ConsumptionDateFlowTests.swift only.
Interfaces: FriendlyFormat.dayLabel, MealNutritionLine(estimate:), EatenDatePicker(selection:timeZone:plannedDate:), DayPicker(selection:timeZone:), FoodHistoryRow(log:), MealConsumptionEditor(batchID:mealID:).
- [x] Add tests for date labels/calendar choice, default partial serving, no raw or duplicate deductions and save/relaunch/failure.
- [x] Implement helpers and history-first Log with visible Change date; date editor Today/Yesterday/calendar and Save date.
- [x] Implement simple consumption editor through the existing InventoryEngine operations; preserve weighed intake and advanced BatchDetail food controls.
- [x] Stats daily rows expose food records/date actions; no calculation changes.

## 2 Today/Plan/meal flow
File: Planning.swift only; new dedicated meal usability native/UI test files.
- [x] Test direct meal eating and correction route, raw/empty/full portions and read-only navigation.
- [x] Meals first, compact nutrition and day browsing; keep preparation visibility and all advanced plan routes.
- [x] MealDetail has clear primary cooking/eating action, source food choice if needed, completed food rows/Change date; advanced duplication/rescheduling behind disclosure.
- [x] Consume shared components from task1; no source schema/core changes.

## 3 Cooking/recipe/pantry clarity
Files: Cooking.swift first CookingView/replacement sheet only, Recipes.swift RecipeDetail, Pantry.swift PantryView; root owns OpenMealApp.swift compact nutrition detail formatting, old FlowTests/CookingReplacementFlowTests, project/version.
- [x] Keep relevant existing regression tests and adjust changed labels/paths; add controls assert for top Start cooking and visible Swap ingredient.
- [x] Move recipe Start cooking to top, short per-serving summary, full nutrition/evidence in details.
- [x] Cooking swaps use44pt targets, pack selection and full nutrition collapse; plain Finish cooking/Save cooked food with unchanged engine call.
- [x] Pantry keeps stock and Shopping/Prepared food prominent; advanced reconciliation/history remain under Manage pantry.
- [x] Simplify repeated NutritionSummary explanations without losing unknown/partial/estimated meaning.

## 4 Integrate and validate
- [x] Review combined source and helpers, failed-save cancellation, original recipe and inventory preservation.
- [x] Run core169+ tests in Swift6.2.4 Docker, schemas/examples, source syntax and deterministic project checks.
- [x] Bump0.5.0(6), update user guide/handoff/progress. No private fixture publication.
- [x] Commit/push authorized branch and run full native CI and unsigned archive. Fix actual failures and rerun affected checks; document exact scope.
- [x] Inspect screenshots and IPA/version/bundle/hash, create new output folder with single IPA and short guide. No reset/reimport needed; physical iPhone not claimed.

## Actual verification

Full native68 at7fc2623 and final related57 atf8dd06d pass. Final source adds only empty-day/accessible-layout refinements after the full suite. Release47163837643 and optional HealthKit compilation pass. Source/full/focused scopes, prior failures and unverified physical acceptance are explicit in docs/VALIDATION_REPORT.md. No data migration or private fixture publication.
