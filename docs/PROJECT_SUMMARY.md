# openMeal project summary

openMeal is an independent native iPhone app for offline pantry tracking, date-specific meal planning, cooking, prepared food and nutrition records. It uses Swift 6, SwiftUI, SwiftData, Charts and Foundation, targets iOS 18+, and has no backend, account, embedded AI, telemetry or runtime third-party libraries. Production starts empty; all demonstration content is explicitly opt-in.

## Implemented workflows

- Pantry definitions and separate lots: shared exact/estimated/unknown stock summaries, legacy `active` status compatibility, purchases, existing stock, date/price corrections, reconciliation, FEFO/manual allocation, storage/freezing, waste/spoilage, durable receipts and safe reversals.
- Reusable recipes with sourced optional nutrition, explicit units/conversions, actual quantities, ordered instructions/timers, photos, revisions, archive/favorites/search and preserved historical recipe/nutrition snapshots.
- Calendar meal plans with specific dates/times/IANA zones, events/preparation tasks, targets, manual edits/duplication/rescheduling, preview/confirmation, activation/archive and protected prepared/consumed history.
- Cooking that deducts raw stock only on confirmed preparation. Prepared portions or measured yield are eaten separately, with partial consumption, leftovers, multiple named containers and apportioned saved nutrition.
- Reviewed seven-day shopping forecasts from the active/nonarchived plan and pantry reserves. Exact shortages remain distinct from package-rounded suggestions. Optional stores/prices retain their currency. Manual rows, adjustment, grouping, sharing and actual purchases work without ChatGPT.
- External food/snack, water, weight and waist logging; date-filtered nutrition/trends/averages, planned versus actual, spending and waste. Missing data stays unknown rather than becoming zero.
- Local photos/thumb caching and explicit safe unused-image cleanup; versioned JSON backups and bounded photo-inclusive packages with validated atomic replace restore.
- Configurable bounded reminders, persisted timer deadlines and deep links. Optional capability-gated HealthKit writes/corrections for owned nutrition/water/body-mass samples and a separate latest-weight read; default entitlement-free builds keep capability access disabled.

## Data integrity and UI

OpenMealCore contains Codable value models and independently tested business rules. StoreState reads legacy version 1 and saves version 2 when new semantics are used. It collects definitions/lots, ledger/receipts/undo snapshots, recipes/plans/meals, prepared batches/consumptions, measurements, shopping, photos, imports, Health metadata, timers and settings. Decimal quantities, nutrients and money retain calculation precision. Unknown values remain optional. Explicit conversion metadata is required across physical dimensions; cooked yield is never guessed.

SwiftData persists one versioned aggregate with autosave disabled. Each operation stages a value copy, validates, encodes and saves before publishing UI state. Failure rolls back; an unreadable store is retained. Operation IDs/fingerprints reject changed retries, and reversals preserve downstream data integrity. Imports do not deduct stock, scheduled time never means eaten, and recipe edits do not recalculate actual historical nutrition.

The five tabs are Today, Plan, Log, Pantry and Stats. Grouped native forms, concise rows, semantic controls, scalable system fonts, light/dark appearance, SF Symbols and local user photos support a compact utility interface. Recipes, prepared food, shopping and Settings are reached from those tabs. Runtime VoiceOver/Reduce Motion and physical-device acceptance remain separate checks.

## JSON and external planning

Seven standalone Draft2020-12 schemas cover meal plans, ingredient catalogues, pantry, recipes, events, weekly context and full backup. Opt-in examples include minimal/weekly plans, exam events, initial pantry and a fictional shopping-preference example. Three synthetic fixtures belong only to Debug UI testing. The parser previews counts, dated schedules, scaled meal nutrition, shortages and conflicts before explicit atomic confirmation. Stable revisions/IDs prevent duplicate or stale imports.

CHATGPT_HANDOFF.md and JSON_SCHEMA.md describe generation without source access. Weekly context has privacy controls; private expenses/notes/profile/measurements can be omitted. Existing definitions should be reused by ID reference because privacy-filtered copies may differ. Backups retain full accounting receipts/history; ordinary plan JSON does not embed photos.

## Repository map

| Path | Responsibility |
|---|---|
|Sources/OpenMealCore|Models, Decimal conversion, inventory, planning/shopping, documents and image references|
|Tests/OpenMealCoreTests|Foundation contracts and integrated accounting/import/restore scenario|
|openMeal|SwiftUI screens, SwiftData adapter, Apple services and assets|
|openMealTests / openMealUITests|Apple persistence/input tests and simulator user flows|
|schemas / examples|Machine-readable contract and opt-in interoperable documents|
|scripts|Deterministic Xcode project generation and development validation|
|.github/workflows|Native simulator validation, manual unsigned archive and protected manual signing|
|docs|Architecture, data/design decisions, handoff, user/build/install guides, evidence and limits|

## Delivery status

Preparation workflow 0.2.0 (3) passes 137 Foundation tests locally/on macOS, all 31 native cases (22 integration + 9 UI), 14 JSON documents against seven schemas, project generation and Apple compilation. Release archive, optional-HealthKit compilation and unsigned packaging pass at dcaff590 (application code identical to d3cbfa7). Task detail/explicit completion and safe undo, named raw marinade portions, separate cooking/eating, partial nutrient subtotals and reader-2 safe revision imports are implemented. A separate local regression validates the supplied private export without publishing it or changing actual inventory/photos/purchases/history/settings. See VALIDATION_REPORT.md for exact evidence and limitations. The user reported the prior SideStore installation; no independent physical-device validation of this update or release publication is claimed.
