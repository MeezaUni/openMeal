# Architecture and contracts

Native iOS 18+, Swift 6, SwiftUI, SwiftData, Charts, Foundation. Windows host; pure Swift domain tests in official Swift 6.2.4 Docker image. macOS/Xcode CI validates Apple-only code. No third-party runtime packages. No openGym code/assets copied (AGPL-3.0); visual reference only: compact 17pt rows, neutral grouped surfaces, meaningful hierarchy, five tabs and concise sheets. SF Symbols and user photos provide legal offline image fallbacks.

## Persistence

`StoreState` is the versioned Codable domain aggregate. A SwiftData `@Model` snapshot stores its encoded payload and generation, with autosave disabled. All UI mutation goes through a main-actor store: copy current aggregate → domain operation → validate → encode → save snapshot → publish state. On save failure rollback and keep prior state, show actionable error. This intentionally keeps atomic accounting/imports simple for a personal dataset; no auto-reset on migration failure. Domain state can round-trip independently of SwiftData. Images are separate validated local files referenced by safe stable IDs, never remote URLs in core screens.

## Shared module and ownership

`Sources/OpenMealCore/Models.swift` defines all public structs. `Measurements.swift` owns unit conversion, validated decimal quantities and nutrition completeness. `InventoryEngine.swift` owns ledger, allocation, batch preparation/consumption, reversal, purchases, reconciliation. `PlanDocuments.swift` owns envelopes, strict validation, atomic import/revisions, weekly export/backup. `PlanningEngine.swift` owns shortages, dates, reminders, statistics/timers. iOS files under openMeal/ are presentation and Apple adapters only. Test each feature in Tests/OpenMealCoreTests; Apple persistence/UI tests have separate Xcode targets.

## Stable interfaces (implementers must preserve)

- `UnitConverter.convert(_ amount: Decimal, from: MeasureUnit, to: MeasureUnit, ingredient: IngredientDefinition?) throws -> Decimal`.
- `NutritionEngine.estimate(_ lines: [RecipeIngredient], ingredients: [IngredientDefinition]) throws -> NutritionEstimate`. Each nutrient is optional; estimate carries warnings. Raw/cooked basis mismatch must be explicit.
- `InventoryEngine.purchase(state: inout StoreState, lot: InventoryLot, operationID: String) throws`.
- `InventoryEngine.prepare(state: inout StoreState, batch: PreparedBatch, operationID: String) throws`. `batch.actualIngredients` includes actual quantities and optional chosen lot IDs; recipe snapshot stored in batch. No consumption logged.
- `InventoryEngine.consume(state: inout StoreState, batchID: String, portions: Decimal, mealID: String?, operationID: String) throws`. For weighed consumption use `consumeWeight(state:batchID:quantity:operationID:mealID:)`. Preserve explicit unit; distribute known nutrition proportionally.
- `InventoryEngine.waste(state: inout StoreState, batchID: String?, lotID: String?, quantity: Decimal, unit: MeasureUnit, operationID: String) throws`.
- `InventoryEngine.reconcile(state: inout StoreState, lotID: String, actualQuantity: Decimal, reason: String, operationID: String) throws`.
- `InventoryEngine.reverse(state: inout StoreState, operationID: String, reversalID: String) throws`.
- `PlanImporter.preview(data: Data, state: StoreState) throws -> ImportPreview`; `PlanImporter.apply(data: Data, state: inout StoreState) throws -> ImportPreview`. Preview never changes state; apply revalidates. Same document/revision/content is no-op, stale revision rejected; same ID/revision different content conflicts. Prepared/consumed meals protected.
- `DocumentExporter.weeklyContext(state: StoreState, from: String, through: String, privacy: ExportPrivacy) throws -> Data`; `DocumentExporter.backup(state: StoreState) throws -> Data`; `DocumentExporter.restore(data: Data) throws -> StoreState`.
- `PlanningEngine.shoppingNeeds(state: StoreState, meals: [ScheduledMeal]) throws -> [ShoppingNeed]`; `DateRules.instant(date: String, time: String, timeZone: String) throws -> Date`.

Public initializer defaults are convenience for Swift callers only; JSON schema explicitly declares required fields. Codable decoding must agree with examples. Domain changes require updating schemas/examples/UI and tests together. `MealState` includes planned/preparing/prepared/consumed/partiallyConsumed/skipped/rescheduled. `StoreState` maintains receipts for idempotency and ledger never overwrites historical nutrition snapshots.

## Time, permissions and backup

Meals are anchored to each plan's IANA zone; device travel changes displayed local equivalent, never silently shifts planned instants. New manually created meals default to the selected profile zone. Reject nonexistent local times, document ambiguous-time policy (earlier occurrence). Timers persist absolute deadlines, not ticking counters. Notifications use stable IDs with a rolling 60-notification limit reserving timer slots; denied permissions never prevent local operations. HealthKit is off in entitlement-free builds. A separately signed capability-enabled variant requests relevant types only, stores sync identifiers/revisions, and touches only its own samples. Physical verification required.

Backups: versioned JSON aggregate plus optional `.openmealbackup` native file package with manifest and bounded image files. Replace restore only, preview + explicit confirmation; validate entire snapshot and images before change. No merge restore without tests. Archives reject traversal, oversized entries and missing/corrupted images. Ordinary plans never embed photos.
