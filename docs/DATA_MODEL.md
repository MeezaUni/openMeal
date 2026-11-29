# Data model and accounting

All domain entities are Codable value types in OpenMealCore. IDs are stable nonempty strings; quantities, money and nutrients use Decimal. No density, count weight, raw/cooked yield, expiry, source data or exact unknown stock is guessed. Counts may be fractional for partial use when explicitly recorded. Ingredient-specific conversions are required between physical dimensions. Rounding occurs for display; calculations retain Decimal precision.

## Aggregate

StoreState version1 contains ingredient definitions; inventory lots; immutable ledger entries; current recipes/revisions; dated plans/meals; events/preparation tasks; prepared batches with recipe/actual ingredient snapshots; actual consumption logs and nutrition snapshots; measurements/water; shopping items; image metadata; import receipts; operation receipts and undo snapshots; HealthKit synchronization metadata; persistent timestamp-based cooking timers; application settings. SwiftData stores a versioned encoded aggregate in one local protected snapshot. This is a personal-scale transactional choice, not a network service. Saving the durable snapshot precedes publishing the UI state. Never overwrite a corrupt or unsupported store with an empty store.

## Identity and history

Definitions and purchases are separate. Buying chicken twice creates two lot IDs referencing one ingredient ID. FEFO is ordered by earliest recorded expiry, then deterministic ID. Unknown quantities stay null/confidence unknown and require reconciliation before exact allocation. An estimated quantity can be used only as a declared estimate, shown as such. Lots retain original and remaining amounts plus storage/status; transactions record each change, including adjustments and reversals. A storage transfer changes location, not nutrition or stock quantity.

Recipes have stable IDs/revisions, ordered ingredient lines/steps and optional local image IDs. Prepared batches freeze recipe data and actual ingredient quantities plus total estimated nutrition; consumption freezes its apportioned nutrient values. Future edits cannot recompute previously consumed nutrition. A plan revision cannot silently alter an already prepared or consumed meal. Imported ID collisions, reused revisions with different content and older revisions are explicit conflicts.

## Accounting invariants

1. Scheduling, plan imports, reading a recipe and opening cooking mode do not alter stock or consumption.
2. A confirmed purchase creates one lot/ledger operation. Checking a shopping item alone does not create stock.
3. Confirmed preparation atomically allocates actual ingredient quantities to lots and creates prepared stock. It does not record calories eaten.
4. Consumption reduces prepared portions or measured prepared weight and records apportioned nutrition; raw ingredients are never deducted twice.
5. Waste/spoilage reduces the specified lot/batch, creates a ledger event and does not create consumed calories. Shared/discarded food is not represented as food eaten by the user.
6. Reconciliation compares measured current stock with recorded current stock and appends an adjustment. It never rewrites past meals.
7. Stable operation receipts survive backup/relaunch. Repeating identical input with the same operation ID is a no-op. Reusing an ID with different input is an error.
8. Any failed operation leaves the complete original state unchanged. Insufficient stock is an actionable error; user must reconcile or purchase, never silently overdraw.
9. Domain undo appends compensating entries and marks affected consumption reversed. Unsafe reversal after downstream changes is rejected; correct/reconcile explicitly instead.

## Nutrition and forecast

Nutrients are optional independently. A missing protein/calorie value remains unknown, with incomplete-estimate warnings, and does not contribute a fabricated zero. Recipe lines scale to servings only after valid units and compatible raw/cooked basis. Prepared weight is measured, never derived from a universal cooking-loss ratio. Weighed consumption allocates batch nutrition by actual recorded yield; equal portions allocate by original portions. Marinade/retained-oil estimates remain explicitly estimates.

Shopping forecasts offset prepared portions once across selected meals, then sum residual recipe requirements and compare compatible units against available lots. Future reservations are forecasts only. Unknown stock and stock approaching expiry produce warnings; no stock is automatically discarded. Missing/invalid conversion produces an explicit error rather than an invented weight.


## Existing stock, corrections and shopping preferences

A manually added opening balance is an adjustment, not a fabricated purchase; original quantity/date/price may remain unknown. Its durable receipt supports safe retries and undo, blocked by subsequent dependent stock use. Lot metadata corrections append a zero-quantity adjustment and preserve current quantities, confidence and storage.

IngredientDefinition optionally stores ShoppingPreference with explicit unit, optional minimum reserve/package quantity/store/package price and currency. Missing preferences decode as nil, preserving v1 backups. Reviewed shopping forecasts add the reserve after prepared food offsets planned meals, subtract known stock, and round positive shortages to whole packages using Decimal arithmetic. Forecast/apply never creates inventory or intake. Expense-private context removes package prices; estimates in different currencies are not summed.
