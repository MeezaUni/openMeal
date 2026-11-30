# Preparation, revision and nutrition workflow

## Confirmed causes before implementation

Today task rows directly wrote completed=true and then filtered completed tasks out. Plan rows exposed no detail/undo action. Marinade task notes were separate from accounting while daily recipes repeated all raw ingredients; no raw stage/batch-input model existed. Nutrition aggregation conservatively erased a whole nutrient total after any missing contribution, with no saved known subtotal. Recipe revision replaced imageID, and completed tasks had to be restated exactly. Timer labels exposed raw seconds.

## Implemented behavior

Task rows navigate. Details show chronological schedule, recipe, scaled ingredients/stock, equipment, instructions, duration, storage and future meals. Completion/undo are explicit. Completed records remain accessible. Legacy Boolean-only completion can be undone without manufacturing food. Actual preparation and task completion share one atomic operation; undo reverses that operation only after dependent cooking/eating/transfers are reversed.

Raw-marinated batches use the existing Decimal ledger and saved nutrition. Explicit preparation deducts raw lots once and creates labelled portions; measured wet portion weights are independent of original raw protein grams. Cooking consumes raw portion fractions, carries saved nutrition and creates ready food. Eating is separate. Raw food cannot be logged as eaten. Named raw portions retain their identity and cannot be split through the generic container action; partial cooking remains supported. Multiple confirmed partial preparations can serve the same meal without replacing its primary history link.

Recipe/plan revision preserves local photos, completed tasks and actual stock/accounting/settings. No ingredient catalogue replacement or purchases are needed for a recipe revision. Planned requirements create no inventory. Reader2 prevents older apps interpreting new semantics; the new reader loads store1 and store2. Startup does not rewrite a snapshot. Explicit new-feature saves advance the aggregate version, without changing the SwiftData model or deleting records. Keep the same bundle/signing identity and do not uninstall/reset/downgrade.

Nutrition retains complete totals and independently calculated known subtotals, including true zero. Missing ingredient/basis/conversion warnings remain visible. Generic/product references are distinct, missing-only and source-labelled. Saved batch/log nutrition is not recalculated from current ingredient edits. Recipe details show whole recipe and per serving. Daily estimates and targets remain distinct; incomplete known subtotals do not establish dietary adequacy.

Whole-stock and edible-yield measurements are distinct. For juice from whole lemons, actual stock debit is a separately entered whole mass while nutrition uses the measured juice quantity. No yield, count-to-mass or litre-to-mass conversion is guessed. Unit-entry corrections are separate from a plan import; ambiguous stock must not be relied on as usable slices.

Defrost details name the portion/food and meal and show actual recorded location. Completing a structured actual-portion task records a reversible location transfer, not eating. Generic raw-food tasks record physical completion only: a single lot's location cannot describe simultaneous partial-lot locations, so the app never moves an entire lot merely because a portion was defrosted. Portion/label/freeze later-use seafood promptly; verify real storage and holding dates.

## Evidence and scope

Regression tests cover explicit tasks and undo, chronological retained visibility, raw→cooked→eat and partial portions, named portion weights, duplicate operations, dependent reversal, source nutrition/history, safe revisions/photos, reader migration and relaunch. Public fixtures are synthetic. Personal backups and generated revision/reports remain outside version control and are used read-only for local regression validation.

Current execution results and CI links are maintained in PROGRESS.md / VALIDATION_REPORT.md. Native syntax parsing is not a substitute for Xcode compilation or actual simulator execution. Physical iPhone update, real notifications, background behavior, product-label verification and full accessibility remain device acceptance checks.

Safety references used in the private recipe guide: [USDA poultry marination](https://ask.fsis.usda.gov/article/What-is-the-safe-way-to-marinate-poultry), [USDA chicken storage](https://ask.fsis.usda.gov/article/What-are-suggested-refrigerator-storage-times-for-chicken), [FoodSafety.gov minimum temperatures](https://www.foodsafety.gov/food-safety-charts/safe-minimum-internal-temperatures). Generic curd/yogurt reference: [USDA SR28 dairy report, NDB01116](https://www.ars.usda.gov/ARSUserFiles/80400525/Data/SR/SR28/reports/sr28fg01.pdf). These generic references do not establish a product-specific label or the user's actual portion weight.

## Known limitations for this handoff

Nutrition is incomplete where count weights or product/blend labels are unknown. Verified generic references remain estimates; no nutrient target is certified by a known subtotal. The supplied export contains photo metadata rather than image bytes; automated checks verify those references remain unchanged, while in-place physical-device update still needs user confirmation. The private validation applies to the supplied snapshot; later protected phone changes can reject a revision safely.

The bread lot's confirmed mass is documented in the private report, but a meal-plan import does not rewrite its recorded unit. Whole-lemon mass is not usable juice until measured. Generic raw-food defrost tasks record physical completion without moving an entire partly used lot; one location field cannot represent several physical locations for a single lot. Advanced recipe/batch/portion relationships are authored through the documented JSON; actual quantities, measured portion weights, storage, cooking, eating and reversals are available in the app.
