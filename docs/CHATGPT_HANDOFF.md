# ChatGPT handoff: create an openMeal v1 meal plan

## Everyday interface 0.5.0

The interface now uses Today/Plan day arrows, a direct I ate this action on ready meals, Change date on recorded food, and Today/Yesterday/planned-date/calendar choices. Save meal is explicit; Finish cooking → Save cooked food remains separate from eating. Swap ingredient still changes only one cooking session. Full nutrition, unit evidence, stock history and other advanced controls remain available under details. These are presentation changes: reader/store3, recipe/ingredient IDs, transactions and backup formats are unchanged from 0.4.0. Do not generate new inventory or consumption merely because the UI has changed.

## Date eaten and one-session substitutions (reader 3)

Consumption records can include paired `consumedDate` (`YYYY-MM-DD`) and `consumedTimeZone` (IANA). This is the actual reported day eaten; `timestamp` remains when the record was entered. Weekly context uses the eaten day. Never infer consumption from a scheduled meal or move recorded intake merely to fit a plan. Ordinary future meal-plan imports must not create or edit consumption. Backups/context containing these fields require `compatibility.minimumReaderVersion: 3`; backup state requires `schemaVersion: 3`. Envelope schema remains 1. Existing reader 1/2 documents remain supported.

Cooking replacements apply to one preparation: the batch's `actualIngredients` and nutrition reflect the substitute; the original `recipeSnapshot` explains the recipe followed. Do not change the catalogue, saved recipe, prepared source portions or historical intake to represent that one-session choice. Future plans should use current measured remaining stock from the latest context. See [dates and substitutions](CONSUMPTION_DATES_AND_SWAPS.md).


You are generating an offline openMeal JSON file for the user to preview and explicitly import. You do not need the app source. Return valid UTF-8 JSON in one file, with no comments or trailing commas. The user should review dates, amounts, nutrition and scheduling before import. Never place commands or executable content in fields.

Use this envelope exactly: `schemaVersion` is 1; `documentType` is `mealPlan`; `documentID` is a stable unique ID for this document lineage; `revision` starts at 1; `createdAt` is an actual ISO8601 timestamp such as `2026-11-29T00:00:00Z`; optional `source` is plain text; `compatibility` is `{"minimumReaderVersion":1}`; `payload` contains one `plan` and arrays described below. Do not use display names as references. IDs match `[A-Za-z0-9][A-Za-z0-9._:-]*`, maximum 128 characters. Keep IDs when revising unchanged objects.

`plan` requires `id`, `revision` (same as document revision), `name`, `startDate`, `endDate`, `timeZone`, `targets`, `archived`. Optional `notes`. Dates use real `YYYY-MM-DD`; times use `HH:mm`; zone is an IANA identifier such as `Asia/Kolkata`. `targets` is an array of objects with required `values`, optional `date` and `waterML`. Nutrition keys in `values` are optional numeric `calories` (kcal), `protein`, `carbohydrates`, `fat`, `fiber`, `sugar` (g), `sodium` (mg). If targets or nutrition are not known, use `{}` rather than zeros or a guessed prescription.

`payload` may include `ingredients`, `recipes`, `meals`, `events`, `tasks`, `shopping`, `batchRequirements`. Omitted arrays are empty. Reuse existing ingredients/recipes by ID reference instead of repeating their definitions from context: private notes and local photo references may have been omitted, so a copied definition can conflict with the original. Include definitions for new ingredients/recipes and explicit higher recipe revisions only. Referenced IDs must exist in current app data or this import.

Ingredients require `id`, `name`, `aliases` string array, `category`, `defaultUnit`, `nutrition` object, `referenceQuantity`, `referenceUnit`, `basis`, `conversions` object, `archived`. Optional fields: `brand`, `barcode`, `imageID`, `servingWeightGrams`, `densityGramsPerML`, `source`, `notes`. Units are exactly `g`, `kg`, `ml`, `l`, `count`, `tsp`, `tbsp`, `pinch`. Basis is `raw`, `cooked`, `asSold`, `unspecified`. Known nutrition must include a real identifiable `source` and the correct reference quantity/unit/basis; otherwise leave nutrition `{}`. Never invent exact branded-product/spice-mix nutrition. Do not substitute raw nutrient data for cooked weights. Count-to-grams needs `servingWeightGrams`; liquid mass needs `densityGramsPerML`; explicit conversions use keys like `"pinch:g": 0.3` only when supplied/verified. Do not invent missing conversions. Aliases do not merge IDs.

Recipes require `id`, `revision`, `name`, `description`, `category`, `cuisine`, `prepMinutes`, `cookMinutes`, `marinateMinutes`, `servings`, `equipment` string array, `ingredients`, `steps`, `substitutions` string array, `tags` string array, `archived`, `favorite`. Optional: `imageID`, `yieldQuantity`, `yieldUnit`, `storageGuidance`, `safety`, `source`, `notes`. Ingredient lines require `id`, `ingredientID`, positive decimal `quantity`, `unit`, `basis`, `optional` boolean; optional `preparation`, `lotID`. Steps require `id`, `text`; optional positive `timerSeconds` (maximum 604800) and `temperatureC`. Give practical instructions and verified food safety guidance; never infer safe doneness from a timer alone. All quantities/nutrition are numeric decimal JSON values, never strings.

Each meal requires `id`, `planID`, `recipeID`, `name`, `date`, `time`, `timeZone`, `type`, positive `servings`, `status`. Optional `batchID`, `notes`. For a new plan use `status: "planned"`, omit `batchID`, and use the plan's zone and a date within its range. Every day can have different recipes, servings and times. Do not create prepared food or consumed history in a plan. The app deducts stock only after a separately confirmed preparation.

Each event requires `id`, `title`, `type`, `date`, `startTime`, `endTime`, `timeZone`; optional `reminderMinutes`, `notes`. End is later than start on the same date; split overnight events. Common event types are `exam`, `gym`, `rest`, `Custom`. Each task requires `id`, `planID` (the importing plan), `title`, `kind`, `date`, `time`, `timeZone`, `completed: false`; optional `mealID`, `batchID`, `notes`. Kinds can describe `prepare`, `marinate`, `defrost`. Tasks can occur before the plan starts. Every task/line/step also needs a stable unique ID.

Each shopping item requires `id`, `name`, positive `quantity`, `unit`, `category`, `purchased: false`; optional `ingredientID`, `store`, `notes`. App shortage preview recalculates from actual known stock. Each planned batch requirement requires `id`, `recipeID`, positive `servings`, nonempty `mealIDs` array referencing this import's meals; optional `notes`. This is a preparation requirement, not a prepared batch or purchase. Keep compatible batches and real portion sizes; no inventory deductions happen from importing these fields.

For revisions, preserve `documentID` and `plan.id`, increase both revisions, and include the full updated plan schedule. Preserve IDs/content of prepared, preparing, partially consumed or consumed meals and completed tasks exactly as shown in current context. Their quantities, status and historical references must not be reset. Preserve batch requirements linked to prepared meals. Omitting a future meal removes it; omitting/changing protected history is a conflict. Same document ID/revision/content is a safe no-op. Changed content with reused revision or stale revisions fails. Recipe IDs accept higher recipe revisions only with historical snapshots protected; same-revision changed recipes fail. Ingredient same-ID changed definitions fail; use an explicit new ID or ask the user to edit locally. Missing photos warn; ordinary planning files should omit image IDs. Unknown optional fields warn and are ignored. Unsupported schema/type, malformed units/dates/references or identifier collisions reject the entire import atomically.

If given a weekly context export, use its current ingredient/recipe IDs, dietary preferences, known remaining lots, prepared portions, exams and schedule constraints. Unknown amounts are unknown, not zero or usable known stock. Do not fabricate expiry dates, purchase dates, expenses, nutrition or body measurements. The context may intentionally omit weight/waist/spending/activity/profile/notes; do not reconstruct them. Context and backup documents are not meal-plan imports. Never tell the user to restore a backup merely to import a plan.

For pantry documents use lot `status: "available"`; legacy `active` is also supported without changing saved records. Use `confidence: "estimated"` for approximate known quantities and `exact` only for verified quantities. Use `unknown` with omitted/null quantities when unmeasured. Estimates count toward availability and are shown with `≈`; unknown quantities are shown explicitly and cannot cover a shortage. Never change quantities or mark estimates exact merely to make a plan feasible.

For the demonstration December 1–7, 2026: December1 Unix Lab14:00–16:00 and evening gym; December2/3/5 morning gym after breakfast; December4 Deep Learning Lab09:00–11:00 and evening gym; December6 rest; December7 Cloud Computing Lab09:00–11:00 and evening gym. Use early breakfast on morning exam days and lunch before December1 exam. These are editable example inputs, never hardcoded app rules or a finalized dietary prescription. Existing pantry is approximate; do not invent stock to satisfy a plan. Targets require user input.

The following is a complete minimal valid example. You can copy its exact structure and expand arrays. It intentionally leaves nutrition unknown. For a complete week provide every date's meals and applicable events/tasks explicitly.

```json
{
  "schemaVersion": 1,
  "documentType": "mealPlan",
  "documentID": "demo-minimal-document",
  "revision": 1,
  "createdAt": "2026-11-29T00:00:00Z",
  "source": "Optional demonstration; review before import",
  "compatibility": {
    "minimumReaderVersion": 1
  },
  "payload": {
    "plan": {
      "id": "demo-minimal",
      "revision": 1,
      "name": "Demonstration December 1\u20137; not a dietary prescription",
      "startDate": "2026-12-01",
      "endDate": "2026-12-07",
      "timeZone": "Asia/Kolkata",
      "targets": [
        {
          "values": {}
        }
      ],
      "archived": false,
      "notes": "Opt-in demonstration. Set nutrition targets with suitable guidance; unknown is not zero."
    },
    "ingredients": [
      {
        "id": "egg",
        "name": "Eggs",
        "aliases": [],
        "category": "Other",
        "defaultUnit": "count",
        "nutrition": {},
        "referenceQuantity": 100,
        "referenceUnit": "count",
        "basis": "raw",
        "conversions": {},
        "archived": false,
        "notes": "Verify label/source before adding nutrition; no nutritional values assumed."
      }
    ],
    "recipes": [
      {
        "id": "minimal-eggs",
        "revision": 1,
        "name": "Eggs",
        "description": "Demonstration quantities; adjust to appetite, labels and equipment.",
        "category": "Meal",
        "cuisine": "Home cooking",
        "prepMinutes": 10,
        "cookMinutes": 20,
        "marinateMinutes": 0,
        "servings": 1,
        "equipment": [
          "Pan or air fryer as appropriate"
        ],
        "ingredients": [
          {
            "id": "minimal-eggs-line-0",
            "ingredientID": "egg",
            "quantity": 2,
            "unit": "count",
            "basis": "raw",
            "optional": false
          }
        ],
        "steps": [
          {
            "id": "minimal-eggs-step-1",
            "text": "Measure ingredients and prepare equipment."
          },
          {
            "id": "minimal-eggs-step-2",
            "text": "Cook using a tested method suitable for the ingredient and appliance. Follow local food safety guidance and a thermometer for animal proteins; do not infer safety from a timer.",
            "timerSeconds": 600
          }
        ],
        "substitutions": [],
        "tags": [
          "optional-demo"
        ],
        "archived": false,
        "favorite": false
      }
    ],
    "meals": [
      {
        "id": "minimal-breakfast",
        "planID": "demo-minimal",
        "recipeID": "minimal-eggs",
        "name": "Eggs",
        "date": "2026-12-01",
        "time": "08:30",
        "timeZone": "Asia/Kolkata",
        "type": "Breakfast",
        "servings": 1,
        "status": "planned"
      }
    ]
  }
}
```

Use at most one nutrition target for each date within a plan, and at most one omitted/null date as its default target. Duplicate dates/defaults are rejected. When reading optional body measurements in context, v1 supports exact `weight`/`kg` and `waist`/`cm` kind/unit pairs; never reinterpret pounds or an unknown kind as one of those measurements. Context waste and purchases exclude undone operations; full backups retain the reversal audit trail.


Ingredient definitions may optionally contain `shoppingPreference` with required `unit` and `currency` (three uppercase letters), and optional `minimumQuantity` (nonnegative reserve), `packageQuantity` (positive), `preferredStore`, `packagePrice` (nonnegative; requires package size). Both quantities use the preference unit; never invent these values. The app's reviewed seven-day shopping forecast distinguishes exact shortage from a package-rounded suggestion. Prices are optional estimates in their own currency, never recorded purchases. Reuse current ingredient IDs by reference so private or locally edited preferences are preserved. See shopping-preferences.json for an opt-in fictional example.

## Reader 2 preparation workflow (app 0.2.0+)

Keep envelope `schemaVersion: 1`; set `compatibility.minimumReaderVersion: 2` whenever using the fields below. Earlier apps reject these documents. The updated app continues reading older reader1 documents and store1 backups; new-feature saves use store2 without resetting the database. Do not downgrade after saving new workflow data.

Dedicated marinade recipes use `stage: "rawMarinated"`, positive `servings`, exact raw ingredient lines and explicit `rawProteinIngredientID` when displaying original raw protein per portion. This is different from measured wet marinated weight. Daily cooked recipes omit those raw ingredients and instead include optional `batchInputs`, each with `id`, source `recipeID`, positive `portions`, optional planned `requirementID`. Sources must be raw-marinated recipes; cycles are rejected. Ordinary recipes omit stage or use `readyToEat`.

A planned `batchRequirements` record may add `preparationTaskID` and `portions`: one planned record per serving, each requiring `id`, `storage` and optional `mealID`, `rawProteinGrams`. Link future meals with `portionIDs`. Requirements and portion IDs are plans, never actual stock. Actual batches are created only after the user reviews quantities, measured portion weights and storage, then confirms preparation. Never place prepared batches, purchases or consumption into a meal-plan import.

Tasks may add `recipeID`, `batchRequirementID`, `portionID`, `quantity`, `unit`, `fromStorage`, `toStorage`. Defrosting text names the food, quantity and associated dated meal. The app shows actual storage when records exist; planned storage is not proof of a completed transfer. Do not invent `completionOperationID` or newly completed tasks. Existing completed local tasks are retained even when omitted; unchanged tasks may retain their IDs. `preparationTaskID` on a requirement can link a retained legacy task to its revised recipe without rewriting its completion history.

Use a higher plan/document revision and higher revisions for changed recipes, while preserving IDs and dated meal IDs. Omit unchanged ingredient definitions, local photo IDs, lots, shopping rows and unrelated events. Ordinary recipe revision preserves its existing local photo. Repeated identical imports are no-ops; conflicts fail transactionally. Revised imports never reset balances, replace measured stock or re-add purchased items.

Recipe lines may add `nutritionReference`: `values`, positive `referenceQuantity`, `referenceUnit`, `basis`, identifiable `source`, and `kind` (`genericEstimate` or `productLabel`). This fills missing nutrients only; existing ingredient values take precedence. Generic references identify the exact food/state and authority and are not verified branded labels. Do not invent egg/fruit weights, serving masses, densities or label data. The app retains complete nutrient `values` and separate `knownValues` subtotals, and labels incomplete estimates rather than treating missing ingredients as zero.

If a recipe uses an edible yield while stock is measured whole (for example juice versus whole lemons), set `requiresStockMeasurement: true` and leave planned `stockQuantity` omitted. Actual preparation must record the whole-stock quantity used separately from the recipe's edible `quantity`. Forecasting does not assume the whole mass is usable juice. Do not write a guessed yield into an import.

See `examples/workflows/marinade-plan.json` (synthetic), the shipped schemas and `docs/PREPARATION_WORKFLOW.md`. No private user database is shipped.


## Reconciled actual inventory and estimated nutrition (reader 2)

Ordinary future weekly plans remain meal-plan imports. They must not invent actual preparation, purchases, health measurements, consumption or completed workouts. Read current context first: raw-marinated prepared portions are already inventory, not a request to prepare their source ingredients again. Use stable ingredient/recipe/portion IDs; never import the original pantry again to create more stock. Keep planned intake, actual logged consumption and provisional targets separate.

Ingredient definitions may include `nutritionKind` (`productLabel` or `genericEstimate`), `servingWeightConfidence`, `servingWeightSource`, `densityConfidence`, `densitySource`. A generic standard edible egg/fruit serving is allowed when the user accepts it, with a named reliable reference, explicit estimated weight and editable confidence/source. Actual measured grams bypass the default nutrition serving conversion; when stock is counted, correct the per-count edible weight to retain integer item accounting. Do not claim an online variant panel is the user's exact physical package. Missing trace nutrients do not hide complete calories/protein/carbohydrate/fat estimates. `referenceKinds` accompanies saved nutrition estimates. Unknown contributions are not zero; partial estimates retain known subtotals.

Oil mass and volume lots remain separate without an explicit ingredient density. Estimated density is configurable and requires source/confidence; conversions preserve estimated stock labels. Never assume a litre is a kilogram. Whole-food stock versus edible yield uses a recipe-line nutrition reference and separate `stockQuantity` actual whole-food debit. Whole lemons are not available juice. A historical pending debit is allowed only through explicit reconciliation: `requiresStockMeasurement`, selected `lotID`, `stockDeductionPending`, nonempty `stockDeductionReason`. It marks remaining whole stock unknown until measured and never assumes a yield. Do not put pending flags into ordinary planned recipes. Recipe lines can mark actual `quantityConfidence` exact/estimated; followed estimates remain estimates after stock deduction.

`DataReconciliationRequest` is a separate, explicitly reviewed operation format (`schemas/reconciliation.schema.json`), not a meal plan. It contains expected source snapshots, same-ID ingredient/lot corrections, a plan revision, confirmed historical preparations, storage/task confirmations and waste operations. The app stages engine transactions atomically, preserves photo identity/purchases/history, rejects later changes, and makes exact retries no-ops. Generate a clean backup by applying the same engine to the source snapshot. Never hand-author actual batch/receipt/undo records. The user chooses guarded in-place apply OR explicit backup restore; never both, never reset automatically. A replay after actual later cooking remains a no-op. Do not use a clean snapshot to overwrite later phone data without the user's explicit restore decision.

Spoiled food is waste/spoilage, never consumption. Archive the ingredient and unused recipes, remove affected scheduled meals through a plan revision and avoid automatic replenishment. Keep historical references and purchase records. Seafood may have intended meal allocations without individually measured physical lots; do not fabricate bags/weights. Unconfirmed source storage must be confirmed in lot details before defrost/cooking.

Photo-inclusive `.openmealbackup` packages contain the authoritative database and private JPEGs. Separate `.openmealphotos` packages contain only image metadata/files and ingredient/recipe mappings by stable IDs (`schemas/photo-archive.schema.json`); they never restore old pantry balances. Export from Plan → Import & export. Photo-only merge preserves existing assignments and rejects conflicting IDs/content. A full photo backup may also supply just images. Clean JSON restore can attach a mapped photo source before explicit replacement. Preserve all original IDs, keep photos private and never require manual reselection when mapping matches. When distributing a package as ZIP, extract it first and select the enclosed native package, not the ZIP. Save and verify a photo-inclusive backup outside the app before any user-chosen reset.

Assigned prepared components use saved batch nutrition in planned daily totals, so editing a future marinade definition does not rewrite the prepared food's estimate. Daily cooking uses the assigned prepared portion plus fresh sides only; no second original chicken/marinade deduction. Eating is recorded separately, and reversals respect downstream stock/portion dependencies. Wet weights, cooked yields and approximate preparation times must not be represented as measured when unrecorded.
