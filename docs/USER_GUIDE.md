# Using openMeal

## Everyday meals and dates

**Today** opens with your meals. Use the arrows to browse a day, **Today** to return, or **Choose day** for a calendar. Browsing does not change food records.

- **Cook a meal:** open it, tap **Start cooking**, check the actual ingredients, then **Finish cooking → Save cooked food**. Cooking uses pantry stock once. It does not mark the meal eaten.
- **Record eating:** open the meal or prepared food and tap **I ate this**. Choose the day, check the servings, then **Save meal**. A linked meal starts with its remaining planned amount, limited by available ready food. Enter what you actually ate. Weighed entry is available when a measured prepared yield exists.
- **Fix a late entry:** open **Log**, find the food and tap **Change date**. Tap **Yesterday**, the **Planned** date, or **Choose another date**, then **Save date**. The same action is available in that meal's food history and Stats. It moves the nutrition to the day eaten without using ingredients again.
- **Swap an ingredient once:** open **Start cooking → Swap ingredient**, choose the pantry ingredient and its amount, and review the stock and nutrition. The saved recipe stays the same. Check the original steps for suitability.
- **Undo accidental eating:** open **Log → Undo**, then confirm. This returns the amount to its prepared food; cooking remains recorded. Later dependent actions can prevent an unsafe undo.

Days without recorded food say **No food logged for this day**. Compact meal summaries show calories and protein with estimated/partial labels. Open nutrition details for carbohydrates, fat, sources and missing values. Advanced storage, food history and recipe controls remain available in expandable sections. **Pantry → Prepared food** shows leftovers and raw marinated portions; raw marinated food must be cooked before eating.

The meal/date workflows and persistence tests pass in the simulator. Physical iPhone installation and complete device/accessibility acceptance remain unverified. See VALIDATION_REPORT.md for the exact test scope.

## Start with your own data

Open Today → Settings. Set your time zone, currency, appearance, equipment and preferences. Nutrition targets are optional; enter your own values or supply dated targets in a plan. openMeal does not calculate a calorie deficit, add exercise calories or interpret a blank target as zero. Save changes. The initial production database has no demo stock or meals.

Pantry → Add ingredient creates a reusable definition. Enter a source when supplying known nutrition; per-reference quantity/unit and raw/cooked basis must agree. Leave unknown nutrients blank. Set serving weight for count-to-mass conversion or density for mass-to-volume conversion only when known. Household conversion overrides can also be provided through documented JSON. Add a photo from Photos or the camera, or keep the category icon. A photo is not required to use an ingredient.

Use **Add existing stock** for food already in your pantry. Enter what remains; the original amount, purchase date and price can stay unknown. This records a reversible opening balance, without adding a purchase to spending history. Choose unknown confidence if you have not measured the quantity; reconcile it before cooking.

Pantry and ingredient detail show the same usable total: `5,000 g in stock` for exact quantities, `≈5,000 g in stock` when estimates contribute, `Quantity unknown` for unmeasured stock, and `No stock` when none is usable. Compatible lots add together; unknown additional stock stays labelled separately. Forecasts count known estimates with a warning, while unknown quantities cannot cover demand or supply cooking amounts. Existing imported `active` lots work automatically after updating the app; no reset or reimport is needed.

Record each new purchase as its own lot with actual amount/unit, confidence, storage and optional dates/price. Purchase mode starts with today's date; clear it if unknown. Never invent a use-by date or purchase date to complete a form. Weigh uncertain stock later using reconciliation. Marking a shopping item checked is separate from the explicit purchase operation.

## Import and manually plan meals

Use Plan → Import & export. Select a JSON file in Files, review its counts, changes, warnings and shortages, then explicitly confirm. Preview alone does not deduct ingredients or alter the current plan. Reimporting identical content is a no-op; an old or changed reused revision is a conflict. Activate the intended plan in the plans list. The app keeps unrelated plans and completed/prepared history.

For manual use, create a recipe under Plan → Recipes or Pantry → Recipes. Choose ingredient quantities/units, servings and ordered steps. Enter timers/temperatures only when appropriate for your cooking method. Save, then add it to the plan on a specific date/time. Calendar dates are independent: the next Monday can have a different meal and time. Edit, duplicate, reschedule or skip a future meal from its detail. A scheduled time passing never records consumption. Events and preparation/defrosting tasks provide context and never silently move meals.

Existing prepared/consumed meals preserve their history. For a replacement, schedule a new meal or resolve the import conflict rather than rewriting consumption. Recipe revisions update future definitions while actual preparations and nutrition retain snapshots.

## Cook, prepare and eat separately

Today shows the active plan's meals, relevant tasks, targets, actual recorded intake, reminders and use-by warnings. Open a meal for ingredients, shortages, nutrition estimates and cooking steps. Expand missing-nutrition details only when needed.

Starting cooking mode does not use stock. Check ingredients, edit actual quantities and work through steps. For optional ingredients, enter **0 to omit**. Timers have persisted deadlines; pausing records remaining time. Enable notification permission and the timer reminder category if you want an alert while the app is backgrounded. Notification delivery remains subject to iOS; in-app deadlines remain authoritative. Keep-screen-awake is optional.

At completion, choose **Finish cooking → Save cooked food** (or **Finish marinade → Save marinade** for raw marinated preparation). This deducts actual raw ingredients once and creates prepared stock. Unknown or insufficient quantities produce a reconciliation/purchase error and leave the whole operation unchanged. This action does **not** log the meal as eaten.

Tap **I ate this** to record servings or measured prepared weight. You may eat less or more than planned; record the actual amount. Nutrition is allocated from the saved preparation snapshot. Weighed eating needs an actual measured original prepared yield, not an assumed raw-to-cooked ratio. Estimates can still be affected by retained oil or marinade loss.

## Batch preparation and leftovers

Plan → Batch preparation exposes imported batch requirements. Open one to scale its recipe to the requested servings and prepare it once. Prepared food is also accessible through Pantry/Log → Prepared food. A completed requirement remains linked through a dedicated requirement ID, not a hidden instruction in user notes.

For a later scheduled meal, choose **Use prepared batch** and select matching prepared food. Alternatively, open prepared food and tap **I ate this**. A linked meal is used when it still has a planned remainder; otherwise this records unplanned eating. Select unplanned consumption if it is not attached to a scheduled meal. Assignment itself does not deduct food; actual consumption deducts prepared stock and never deducts raw ingredients again. A meal can be completed while the larger batch still has leftovers.

Use **Separate into named container** to move measured weight or portions into another box. The transfer preserves total prepared stock and nutrition. Several matching containers can contribute to one scheduled meal; its original preparation link remains intact and each actual log retains its source container. Use **Eat from another prepared container** from the meal when needed.

Waste or food given away uses **Record waste / food given away**. It removes the indicated prepared amount without adding your consumed calories. Lots support raw-food waste as well. Choose Spoiled food to classify a loss as spoilage; it remains separate from intake and supports safe reversal. Storage transfer, freezing and defrosting metadata are recorded together so they can be reversed safely.

## Shopping, reconciliation and corrections

Open Shopping → Review next7 days' shortages. It uses the active plan, or nonarchived plans when none is selected, in the profile's calendar time zone. Prepared portions offset demand once, then recipe needs are compared with compatible pantry stock. The preview shows required/available/shortage amounts and warnings. Confirming replaces the listed unpurchased ingredient rows for those meals, including manual quantities; purchased and unrelated rows remain. A changed plan/stock/list rejects a stale preview. Use an item's actions menu to adjust exact shortages to actual package quantities, add store/category/notes, and share the list as text. Recording the actual purchase increases stock exactly once, with actual price/currency where supplied.

In a lot, reconcile against a measured remaining amount and optionally explain the difference. Bulk reconciliation accepts measured entries for several lots; blank entries stay unchanged and the review is saved atomically. Adjustments appear in transaction history without changing old meals.

Use a transaction's reversal action for a mistake. It appends compensating ledger entries, restores affected state and marks erroneous food logs reversed. Later dependent actions can block undo; reverse those first or make an explicit correction/reconciliation. Data is never merely hidden to make the stock balance look right.

## Log and Stats

The central Log tab records external meals/snacks, water, body weight and waist. External food never automatically uses pantry stock. Enter nutrition for the amount actually eaten and leave unknown values blank. Consumption corrections use reversals; measurement/water edits are local records.

Stats separates planned and recorded intake, shows known daily nutrients/water, weight/waist and a labelled smoothed weight trend, spending and food removed. Select 7/30/90 days or a custom range. Missing days/measurements are omitted. Weekly averages use known recorded daily totals, not assumed zero intake on unlogged days. A trend is not an actual measurement.

## Weekly planning with ChatGPT

1. Reconcile pantry and check leftover batch amounts, opened food and dates.
2. Open Import & export → weekly context. Select the date range and optional privacy fields. Review the preview, then save/share JSON.
3. Upload the context with docs/CHATGPT_HANDOFF.md to ChatGPT. Discuss preferences, groceries, schedule and your own targets.
4. Ask for a version1 mealPlan document with stable IDs and a higher revision for an existing plan.
5. Import, review and activate it. Resolve conflicts explicitly; completed meals and inventory history remain protected.

Context excludes photographs by default. Weight, waist, spending, activity, profile and notes are independent opt-ins. Review the exported file before sending it to another service. The app itself does not contact ChatGPT or any AI API.

Portable exports can also save an ingredient catalogue, current pantry balances or recipes. These include definitions and notes, omit local photos, and can be imported into an empty installation. Pantry export does not transfer accounting history or create purchase records; use a complete backup for that purpose.

## Backups and permissions

Use Import & export → photo-inclusive backup for a portable `.openmealbackup` file package. It contains the complete JSON manifest plus local photos. JSON-only backups contain image references and require those files to still exist locally. Save to Files or share explicitly.

Restore first validates and previews the entire replacement. Make a backup of your current data, then confirm replace-restore. Invalid files, missing/corrupt photos or unsafe package paths must reject before replacing the database. Restore is deliberately replacement rather than an untested merge. An unsupported/corrupt database is never silently erased at startup.

Notification permission is optional and categories/quiet hours are configurable. HealthKit is disabled in entitlement-free builds; compatible signing and actual device verification are required before enabling it. Local nutrition, measurements, pantry and cooking stay usable without HealthKit. The implemented Health adapter synchronizes owned food/water/weight records and corrections; reading an activity dashboard is a documented remaining gap.

Settings → Data management offers backup before a separately confirmed erase. Erasing local data does not grant permission to delete unrelated Apple Health samples. Do not use this destructive action to diagnose an import problem.

## Demonstration files

`examples/` contains opt-in fixtures, including the requested approximate pantry and December exam schedule. They are demonstration data, not a finalized diet prescription. Unknown branded nutrition, uncertain quantities and absent purchase/expiry dates remain unknown. Do not import all examples into your real database simply to try the interface; use a separate test installation or a backup first.

Pantry filters search names, aliases, brands and barcodes; filter by category/storage, include archived ingredients, hide empty known stock, and sort by name/category/use-by date. Recipe filters expose archived items and favorites. Activating an archived plan unarchives it; archiving the active plan clears its selection and suppresses its meal/prep reminders. Independent tasks and running timers remain. Date pickers for planning, statistics and weekly export follow the profile time zone.

Open a lot > Edit lot details to fill or correct its purchase/use-by dates, total price, currency and notes. Blank fields stay unknown. This records a reversible correction and preserves current quantity, even after preparation has used part of the lot. Quantity corrections remain a separate reconciliation action. Later dependent stock operations may need to be reversed before undoing an earlier correction.


Ingredient detail → **Shopping preferences** saves an optional pantry reserve, package size, preferred store and price per package. Both quantities use the selected unit; conversions must be known. The shopping preview includes reserves even without scheduled meals and keeps exact shortages separate from whole-package purchase suggestions. Review and confirm replacement before changing the list. Existing explicit store choices are retained. Price estimates are optional and never add expenses or stock.


## Reconcile already completed work

First save a photo-inclusive backup outside the app. Open Import & export → Reconcile exported data, choose the reviewed request, inspect the preview and confirm explicitly. It posts only confirmed corrections/preparation/waste against the expected snapshot; repeated identical requests change nothing. A stale snapshot fails safely. Actual prepared chicken must not be prepared again. Open task rows for details; explicit actions complete/undo with downstream protection. Confirm uncertain food storage in lot details before defrost/cooking. Log eating separately.

For a clean alternative, extract the reviewed full photo package and preview backup restoration before explicit replacement. It already contains photos and ledger history; do not import component pantry/recipe documents as well. Mapped photo export/import can recover image associations separately without restoring old pantry balances. See RECONCILIATION_WORKFLOW.md and INSTALLATION_GUIDE.md.
