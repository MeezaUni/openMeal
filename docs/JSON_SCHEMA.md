# openMeal JSON v1

## Reader 3: date-only consumption

`ConsumptionLog` accepts paired optional `consumedDate` and `consumedTimeZone`. Valid dates are real `YYYY-MM-DD` calendar days; zones are IANA identifiers. The pair represents the reported day eaten and overrides timestamp-based day grouping. `timestamp` retains its original entry time. New dated intake and date corrections require store version 3 and minimum reader 3 in backup/context envelopes, while the envelope `schemaVersion` remains 1. Both fields absent preserves legacy timestamps, fingerprints and reader 1/2 compatibility. Metadata corrections create independent receipts without inventory undo; the original intake can still be reversed.


openMeal accepts UTF-8 JSON documents up to 20 MiB. Import preview validates a copied state and displays changes, nutrition completeness and grocery shortages. Only explicit confirmation applies an import. Text is data and is never executed. Examples are opt-in demonstrations, never automatically seeded personal data. The shipped Draft 2020-12 schemas describe JSON shape; Swift validation additionally checks references, real calendar dates, local-time existence, unit convertibility and accounting invariants. Run `python scripts/validate_examples.py` and `swift test`.

## Shared envelope

Every document requires `schemaVersion: 1`, `documentType`, `documentID`, `revision`, `createdAt`, `compatibility: {"minimumReaderVersion":1}`, and `payload`. Optional `source` is explanatory text. Timestamps are ISO8601 UTC, for example `2026-11-29T00:00:00Z`. Dates use `YYYY-MM-DD`; local times use 24-hour `HH:mm`; time zones use IANA identifiers such as `Asia/Kolkata`. A nonexistent DST local time is rejected; an ambiguous time uses its earlier occurrence. Device travel does not reinterpret a plan's zone.

IDs are 1–128 ASCII characters matching `[A-Za-z0-9][A-Za-z0-9._:-]*`. Objects in each collection must have unique IDs. IDs never derive exclusively from a display name. Revisions are integers 1–1,000,000. Unknown critical versions/types fail. Unknown optional fields are ignored with their paths listed in preview warnings; therefore a typo cannot add behavior. Do not rely on an unsupported field. Known fields with wrong types fail.

| Type | Payload | Import behavior |
|---|---|---|
| `mealPlan` | required `plan`; optional arrays `ingredients`, `recipes`, `meals`, `events`, `tasks`, `shopping`, `batchRequirements` | New plan or higher-revision replacement of that plan's applicable schedule |
| `ingredientCatalogue` | `ingredients` | Add identical/new definitions; changed same-ID definitions conflict |
| `pantry` | `lots`; optional `ingredients` | Add initial lots; existing changed lot conflicts and requires reconciliation |
| `recipes` | `recipes`; optional `ingredients` | New recipes or higher recipe revisions with history protection |
| `events` | `events` | Add optional calendar data; changed existing event requires local edit/new ID |
| `weeklyContext` | `context` plus relevant arrays | Read-only export for planning; never applied as an import |
| `backup` | `state` | Validated replace restore only; never merged |

`DocumentPayload` has a custom decoder: omitted collection arrays mean empty arrays. Its encoder may emit unused empty collection arrays, which are permitted. Other domain objects use ordinary Codable: every nonoptional field below or in the schema is required even when its Swift initializer offers a default. Optional values may be omitted or null. JSON numbers are decimal quantities, not strings. Supported units are exactly `g`, `kg`, `ml`, `l`, `count`, `tsp`, `tbsp`, `pinch`. Quantities are positive and at most 1,000,000,000; remaining inventory may be zero. Unknown quantity is omitted/null with `confidence: "unknown"`, never a fabricated zero. Known nutrition requires an identifiable `source`; missing nutrients stay omitted/null. Count-to-mass, density and spice pinch conversions need explicit ingredient metadata.

## Planning objects

- `plan`: required `id`, `revision`, `name`, `startDate`, `endDate`, `timeZone`, `targets` (array), `archived` (boolean); optional `notes`. Plan revision equals document revision. `targets` entries require `values` (nutrition object); optional `date`, `waterML`. An empty `values` means unknown/unset targets, not zero.
- `meals`: each requires `id`, `planID`, `recipeID`, `name`, `date`, `time`, `timeZone`, `type`, `servings`, `status`; optional `batchID`, `notes`. Use `planned` for new plans. Status enum: `planned`, `preparing`, `prepared`, `consumed`, `partiallyConsumed`, `skipped`, `rescheduled`. Date must lie within the plan and zone must equal its zone. Existing recipe references or definitions in the same import are accepted.
- `events`: each requires `id`, `title`, `type`, `date`, `startTime`, `endTime`, `timeZone`; optional `reminderMinutes`, `notes`. End must follow start on the same calendar date. Split an overnight event at midnight. `gym`/`activity`/`workout` types can be excluded from context exports.
- `tasks`: each requires `id`, `title`, `kind`, `date`, `time`, `timeZone`, `completed`; optional `planID`, `mealID`, `batchID`, `notes`. For plan imports `planID` must identify the importing plan. `kind` may describe `prepare`, `marinate`, or `defrost`. Tasks may precede the first plan day.
- `batchRequirements`: each requires `id`, `recipeID`, `servings`, `mealIDs` array; optional `notes`. This records planned shared preparation, not prepared food. It never deducts stock or fabricates a batch. Referenced meals must belong to this import.
- `shopping`: each requires `id`, `name`, `quantity`, `unit`, `category`, `purchased`; optional `ingredientID`, `store`, `notes`. Illustrative suggestions do not imply purchase. Shortages are recalculated from known usable lots and remaining prepared stock.

## Ingredient, recipe and pantry objects

Ingredient required fields: `id`, `name`, `aliases` string array, `category`, `defaultUnit`, `nutrition`, `referenceQuantity`, `referenceUnit`, `basis`, `conversions` object, `archived`. Optional: `brand`, `barcode`, `imageID`, `servingWeightGrams`, `densityGramsPerML`, `source`, `notes`. Nutrition keys are optional nonnegative decimal `calories`, `protein`, `carbohydrates`, `fat`, `fiber`, `sugar`, `sodium`; calories are kcal, macros/fiber/sugar g, sodium mg, per stated reference quantity/unit/basis. Basis enum: `raw`, `cooked`, `asSold`, `unspecified`. Conversion keys use `from:to`, for example `"pinch:g": 0.3`; reverse conversion is supported. Aliases assist display/search and never merge different IDs. Duplicate normalized names are allowed; stable ID collisions are explicit. Missing image references warn and use an SF Symbol fallback.

Recipe required fields: `id`, `revision`, `name`, `description`, `category`, `cuisine`, `prepMinutes`, `cookMinutes`, `marinateMinutes`, `servings`, `equipment` string array, `ingredients` array, `steps` array, `substitutions` string array, `tags` string array, `archived`, `favorite`. Optional: `imageID`, `yieldQuantity`, `yieldUnit`, `storageGuidance`, `safety`, `source`, `notes`. Yield quantity requires yield unit. An ingredient line requires `id`, `ingredientID`, `quantity`, `unit`, `basis`, `optional` boolean; optional `preparation`, `lotID`. A step requires `id`, `text`; optional `timerSeconds` (1–604800), `temperatureC`. Recipe duration fields are nonnegative minutes, at most 100800. Nutrition estimates remain incomplete when any required source nutrient/conversion/basis is unknown.

Lot required fields: `id`, `ingredientID`, `unit`, `confidence`, `currency`, `storage`, `isOpened`, `status`. Optional: `originalQuantity`, `remainingQuantity`, `purchaseDate`, `price`, `expiryDate`, `openedDate`, `frozenDate`, `notes`. Confidence enum is `exact`, `estimated`, `unknown`. Unknown lots are not usable known stock for FEFO or shortage calculations. Dates and branded nutrition must come from user input/labels, never guessed. Initial pantry import establishes a baseline; later purchases use the purchase operation and corrections use reconciliation.

Use `status: "available"` for new inventory. Existing/imported `active` is a supported compatibility alias. Availability checks trim whitespace and ignore case; stored status strings, import fingerprints and accounting history stay unchanged. Other statuses are retained but excluded from usable stock. No database migration or reimport is needed.

Pantry, ingredient detail, forecasts and cooking share inventory availability rules. Positive exact quantities display `5,000 g in stock`; estimates display `≈5,000 g in stock`. Unknown stock displays `Quantity unknown` and never offsets demand or supplies cooking quantities. Multiple known lots convert using explicit metadata and add together; any estimated contribution marks the combined amount approximate. Additional unknown lots remain labelled alongside the total. Empty or excluded lots produce `No stock`. Without a required conversion, known quantities remain visible in separate unit groups; forecasts warn and exclude them from the requested-unit total rather than guessing. Cooking can use a lot only when it converts directly to the recipe unit.

## Revision, atomicity and history

A document ID is tied to one type. The same ID/revision/canonical content is a no-op, including after restore/restart. Same revision with different content conflicts; lower revision conflicts. Canonical JSON preserves array ordering, normalizes object key order, and includes unsupported optional fields in identity. Preserve the original file when retrying; changing `createdAt` is changing content. Import records persist a collision-free canonical representation. A higher plan revision must keep the same plan ID, increment both revisions and retain unchanged IDs. Unrelated plans/ledger/batches/consumption/measurements/Health metadata are preserved.

Prepared, preparing, partially consumed and consumed meals (or meals with accounting references) must be supplied unchanged on plan revision. Completed preparation tasks must also be supplied unchanged. The preview reports a conflict instead of silently rewriting history. Future meals may change or disappear. Ingredient definition changes require an explicit local edit/new ID. Recipe changes require a higher recipe revision; historical prepared/consumed references require their immutable recipe/ingredient snapshots. Reusing a recipe revision with changed content or importing a stale recipe revision fails. Future schedules can adopt a new recipe ID when a collision cannot safely be resolved. Existing events/shopping IDs with changed content conflict rather than overwrite unrelated edits.

Any parsing/validation/conflict error throws an actionable error and leaves the original aggregate unchanged. Preview does not reserve an import or mutate stock. Apply repeats validation against current state, so a stale preview cannot bypass a conflict. Scheduling, batch requirements and opening cooking mode never mutate stock.

## Context privacy

`context` requires `from`, `through`, `privacy`, `settings`, `batches`, `consumptions`, `measurements`, `waste`, `purchases`, `plans`, `nutritionSummary`; optional `grocerySpending`. `privacy` requires boolean `includeWeight`, `includeWaist`, `includeExpenses`, `includeActivity`, `includeProfile`, `includeNotes`. All default false in the native export API. Weight/waist measurements, expenses/lot prices, activity events, identifying profile fields and free-text notes are removed according to those choices. Photos are excluded by clearing references. Ingredient/recipe definitions and preferences support future planning. Nutrition summary includes only unreversed consumption in the selected range and stays unknown for missing nutrients. Export preview must show the actual serialized document before sharing. A full backup is comprehensive and is not a privacy-filtered context export.

## Portable exports

Import & export can save standalone ingredientCatalogue, pantry and recipes envelopes. They include referenced ingredient definitions, retain stable IDs and notes, and omit local photo references. Recipe exports clear device-specific lot selections. Pantry exports contain current lot balances as baseline stock; importing one creates no purchase ledger or receipts. A matching existing definition/lot imports safely; a conflicting ID rejects atomically. Use a full backup to preserve preparation, consumption and accounting history. Each exported file is validated against the actual importer before being offered for saving.

## Backup and images

`payload.state` contains `schemaVersion`, `ingredients`, `lots`, `transactions`, `recipes`, `plans`, `meals`, `events`, `tasks`, `batchRequirements`, `batches`, `consumptions`, `measurements`, `water`, `shopping`, `images`, `imports`, `receipts`, `healthSync`, `timers`, `settings`. All arrays, even empty arrays, are required. The backup schema documents exact historical snapshot, receipt/undo and timer fields. JSON backups carry the image manifest rather than embedding image bytes. Restore validates the whole aggregate before the persistence adapter replaces it; user confirmation is mandatory. There is no merge restore or implicit reset/migration. Unsupported versions fail without touching the store.

The Apple adapter's photo-inclusive `.openmealbackup` package must carry a manifest plus bounded local image files and validate contents before commit. Image manifests prohibit path separators, `..`, colons, empty/oversized files (20 MiB max per image). Core JSON validation cannot inspect image bytes; byte-level archive/photo validation belongs to the native adapter and must be separately verified. No claim of safe photo-package restore follows merely from passing JSON tests.

## Examples

`minimal-meal-plan.json` is a complete small import. `complete-weekly-meal-plan.json` contains 28 date-specific meals for December 1–7, 2026, the three lab exams, morning/evening gym/rest timing, ingredient weights, tasks, planned batch requirements and grocery suggestions. Targets and nutrition remain unset pending verified input. `exam-schedule.json` includes all ten supplied December exam events. Catalogue/recipe/pantry files may be imported separately; overlapping identical stable IDs are safe. Importing the same plan or optional events in a different sequence may produce explicit ID conflicts if definitions were locally changed. `backup-example.json` is an opt-in demonstration snapshot; replace restore deletes the current dataset only after explicit confirmation.

The demonstration backup/context fixtures include a prepared tandoori batch produced through the actual purchase/preparation engine, with immutable recipe/ingredient snapshots, durable operation receipts and signed ledger deductions. Their extra measured chicken/chili lots are explicitly fictional demonstrations, separate from `initial-pantry.json`; they are not claims about the user's real stock. No purchase/expiry dates or product nutrition were invented. The context is generated with the default privacy exclusions.

`grocerySpending` sums dated lots only when every matching price is known and all matching lots use the exported profile currency. It is absent when dates/prices are insufficient or currencies differ. Individual lot amounts retain their own currency; INR/AED or other currencies are never added together and no exchange rate is invented. It must not be read as a complete expense report when input history is incomplete. Ledger quantities are signed (preparation deductions are negative), while requested recipe/meal quantities are positive. Reversed historical consumption can retain references to a reversed purchase lot through validated durable undo snapshots; active records still require live references. Historical ingredient snapshots are never reinterpreted using subsequently edited ingredient conversions.

## Prepared requirement linkage

PreparedBatch has optional `requirementID` identifying the imported BatchRequirement fulfilled by actual preparation. It is accounting metadata, separate from user notes. One live batch may fulfill each requirement. Repeated preparation with a different operation ID is rejected; reversing preparation permits a new preparation. A later plan revision cannot remove or rewrite a requirement that already produced prepared stock. Existing backups without this optional property remain valid.

Within each plan, nutrition target `date` values must be unique. At most one target may omit/null `date` as the default; a dated target can override that default. Different plans can use the same dates. Duplicate dates/defaults reject the entire import or restore instead of relying on array order.

Body measurement v1 records support exactly `kind: "weight", unit: "kg"` and `kind: "waist", unit: "cm"`. Both values are case-sensitive, and `value` must be a positive decimal. Unsupported kinds, pounds or mismatched units reject backup restoration; they are never silently interpreted as kg/cm. Weekly context exports include these records only when their corresponding privacy option is enabled.

Weekly context waste/spoilage and purchase lists contain active operations only: transactions whose operation receipt has no `reversedBy`. Undo keeps both the original ledger entry and its reversal in a full backup; neither changes historical audit data simply to filter an export.


## Optional shopping preferences

IngredientDefinition optionally carries `shoppingPreference`: required `unit` and three-letter `currency`; optional nonnegative `minimumQuantity`, positive `packageQuantity`, `preferredStore` and nonnegative `packagePrice`. A package price requires a package size. Quantities use the preference unit, which must explicitly convert to the ingredient default unit. Missing/null preferences preserve the previous v1 behavior; existing documents/backups remain valid.

The native seven-day shopping preview adds the configured reserve to upcoming raw ingredient demand (after prepared food offsets meals), then subtracts known pantry stock. Reserve-only ingredients are included even without scheduled meals; archived standalone staples are excluded. A shortage of350g with500g packages suggests500g. Packages round up with Decimal arithmetic. Estimated prices remain in their own currency and never become purchases. Expense-private context omits package prices. `ShoppingNeed` has optional `preferredStore`, `estimatedPrice` and `currency`; its existing `shortage` and `suggestedPurchase` remain distinct. Explicitly confirming the reviewed list changes shopping rows only.

`examples/shopping-preferences.json` is a separate opt-in, fictional reserve/package/store/price example with a unique ingredient ID and unknown nutrition; it does not supply stock.

## Reader2 additive workflow

Envelope schema remains1; minimumReaderVersion may be1 or2. New batch/task/nutrition semantics require2. The app reads legacy store1 and new store2; explicit new-feature saves advance store version without reset/startup rewrite. Optional nil fields remain omitted so old canonical import/operation fingerprints stay valid. See PREPARATION_WORKFLOW.md and the Reader2 section of CHATGPT_HANDOFF.md for stages, batch inputs, planned portions, structured tasks, nutrition references/known subtotals and whole-stock measurement fields. The synthetic example under examples/workflows is validated recursively by scripts/validate_examples.py.

Import fingerprints retain both decoded known values and raw JSON structure. Platform writer formatting differences may be accepted only after exact known-value comparison (including Decimal precision) and strict raw content/type/UTF-8 comparison. Unknown-field edits still conflict, and a duplicate does not rewrite the stored receipt.


## Guarded reconciliation and mapped photographs

Nine schema files now cover the seven ordinary document types, a separate guarded reconciliation request and a private mapped photo manifest. Ordinary meal-plan imports retain their restrictions: actual preparation/consumption/history and differing ingredient definitions cannot be smuggled into planning payloads. Reconciliation requires expected source states and explicit corrections, engine preparation inputs, storage/task confirmations and waste. Its nested planDocument follows the meal-plan envelope. Generate completed snapshots with engine operations and DocumentExporter.backup, never by inventing receipts. Repeated identical reconciliation is a no-op; mismatched later states reject without partial changes.

Ingredient estimate provenance uses nutritionKind, servingWeightConfidence/Source and densityConfidence/Source. NutritionEstimate.referenceKinds aggregates product-label/generic provenance. Numeric actual line quantityConfidence is exact/estimated. Historical pending whole-stock usage requires stockDeductionPending, selected lot and stockDeductionReason; planned recipe lines cannot contain the pending flag, and ordinary prepare disallows bypass. Recipe-line nutritionReference can describe edible juice independently of whole fruit stock when the whole-stock definition has no edible reference.

PhotoArchive manifests contain images plus ingredientImages/recipeImages entityID-imageID associations, without pantry/history. Native packages additionally contain bounded flat JPEG entries. Existing full backups can serve as photo sources without importing old balances. Store/document reader1 remains readable; reader2 is required for added semantics and nil optional fields stay omitted for durable legacy fingerprints. Do not downgrade to a reader without these features. Fingerprint strings may contain canonical whole documents and are bounded by the20MiB import limit rather than ordinary note-length limits. Validate actual large generated backups, not just minimal examples.
