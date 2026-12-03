# Everyday openMeal usability

User intent: the user finds all primary flows confusing, particularly correcting late meal dates. Their request delegates the interface decisions. Keep the native five tabs and existing data/accounting. Improve the daily journey rather than applying a new visual theme.

Approaches considered: (1) add help text only; retains hidden actions and long screens, insufficient. (2) reorganize existing views around meals and explicit actions, with shared date controls and progressive disclosure; selected implementation approach. (3) replace navigation and data models; adds migration risk and unnecessary relearning, rejected.

Today: meals appear before long nutrition details. Human-readable dates and previous/next/today navigation. Clear meal statuses: Planned, Ready to eat, Partly eaten, Eaten, Skipped. Nutrition shows a compact honest summary; targets/details expand. Preparation tasks remain accessible and completed tasks remain discoverable.

Meal detail: primary Start cooking for uncooked meals; I ate this for available ready food. The eating sheet asks date and amount, with Today/Yesterday/planned-date shortcuts and a full calendar option. Saving uses the existing atomic engine and a stable operation ID; it never prepares raw food or deducts raw ingredients again. Fully eaten meals show their actual food history and visible Change date buttons. Partial food and leftovers retain existing batch controls.

Food history: place recorded meals before secondary quick logs, group by reported day, show short kcal/protein summary with partial/estimated qualifiers. Every entry exposes Change date. Use a clearly labelled date editor with Today, Yesterday, scheduled date and a calendar. Show a readable selected date and Save date. Details contain the original timestamp and full nutrition. Stats links directly to the food records/date editor. No date changes merely by opening or switching calendar days.

Cooking and recipes: place Start cooking near the top of recipe details. Swap ingredient is explicit and remains one-session only, with a 44pt target. Keep actual source portion/quantity review. Specific pack selection, nutrition evidence and advanced controls collapse. Finish cooking then Save cooked food explicitly confirms pantry deductions; eating remains separate. Raw marinade safety and prepared portion identities stay intact.

Pantry: keep stock list prominent, simple routes for prepared food and Shopping; advanced reconciliation/history under Manage pantry. Keep all ingredient IDs/photos/lots/measurements unchanged.

Visual decisions: existing system background and grouped surfaces, existing green accent, system font, leading alignment, 17pt body, clear 22pt section headlines, 44pt minimum controls, Dynamic Type and dark mode. No decorative dashboards. Unknown nutrition remains unknown; estimates/subtotals keep their meaning without long repeated warnings.

Shared interfaces owned by history/UI implementer:
- FriendlyFormat.dayLabel(_ day:String, zone:String, relativeTo:Date = .now) -> String
- MealNutritionLine(estimate: NutritionEstimate)
- EatenDatePicker(selection: Binding<Date>, timeZone:String, plannedDate:String? = nil)
- FoodHistoryRow(log: ConsumptionLog) with Change date, full details and existing undo.
- DayPicker(selection: Binding<Date>, timeZone:String)
- MealConsumptionEditor(batchID:String, mealID:String? = nil), defaulting to available outstanding meal servings; quantity and date reviewed before explicit Save meal.

Constraints: no new store schema, migration, reset, import, new dependencies, purchase/stock fabrication, automatic consumption, changed recipe quantities or private data publication. Plain UI labels may change but stable accessibility identifiers should be retained where appropriate. Existing advanced functionality stays reachable. Builder may choose exact layout/code decomposition inside the above constraints.

Acceptance: native tests correct an existing date using Yesterday and calendar, start late eating directly from a planned meal, save a partial serving with exactly one ready-stock debit, show updated history in meal/Log/Stats, cancel without mutation, replace an ingredient for one cook, preserve original recipe and photos. Run all core/schema tests, native integration and relevant/full UI tests, build IPA. Report actual scope and physical-device limitations.
