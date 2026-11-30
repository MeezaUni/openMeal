# Validation evidence

## Preparation workflow 0.2.0 — native validation pending

Local Swift6.2.4 Docker:137 core tests pass,0 failures. Includes36 new regressions for partial nutrition, safe revisions and raw preparation/task accounting. All14 public JSON documents validate7 schemas; native syntax, deterministic89-object project and whitespace checks pass. A separate ignored local regression restores the supplied private backup, previews/applies the personal revision, verifies inventory/photos/settings/history preservation, repeats import and roundtrips backup:1 passed,0 failed. Private inputs/output never enter Git or CI. Both source attachment hashes remain unchanged.

Read-only code review identified named raw portion split identity, changed-ingredient fallback evidence, standalone assigned-stock overpreparation and named-meal duplication pitfalls. Fixes reject unsafe raw splits, clear ingredient-specific evidence, account for assigned primary batches, and disable duplication until fresh allocations exist. Regression coverage was added. Initial native run46461888409 compiled and executed31 cases:28 passed and3 failed. All3 failures were prior stock-label assertions caused by a Windows cp1252 editing roundtrip corrupting Unicode display symbols. Source bytes were restored to UTF-8 and an editing rule added. The9 UI/22 integration cases include the new task flows. Late-completion regression also verifies actual defrost date rather than scheduled date. Updated native execution and matching IPA remain pending; no physical update is claimed. See PREPARATION_WORKFLOW.md.

## Inventory update — current validation

Source `7fdb2425f2a090f46791fb3aaad3ac4e9c702576` fixes the confirmed `active` versus `available` mismatch with shared read-only inventory calculations. See [the detailed root cause and regression report](INVENTORY_STOCK_FIX.md). All 101 Foundation tests pass on Windows Docker and macOS. All 12 JSON documents pass 7 schemas; deterministic generation (81 objects), native syntax and whitespace checks pass. Apple app/test compilation and **22 native tests pass (15 integration +7 UI), with 0 failures/skips/expected failures**, in [native run46375189397](https://github.com/MeezaUni/openMeal/actions/runs/46375189397). Downloaded `build/ci-stock-7fdb242/test-summary.json` confirms all 22; the real import-refresh case passes and its inspected screenshot shows `≈5,000 g in stock`. The persistence test confirms an existing saved snapshot retains byte-identical payload/generation and its recipes/plans/meals.

[Unsigned run46375203643](https://github.com/MeezaUni/openMeal/actions/runs/46375203643) passes Release archive, separate optional-HealthKit compilation and packaging at the same source. Inspected IPA: 1,140,830 bytes, arm64/iPhoneOS, iOS18 minimum, `app.openmeal.personal`, version0.1.1(2); no profile/signature resources/LC_CODE_SIGNATURE. SHA256: `586e99eb1bad2c41dc7651a7458ea4da3e9965505bed1c236977c925ba5cee59`. Desktop copy: `C:/Users/MAK/Desktop/openMeal-stock-fix.ipa`. Prior Desktop IPA retained.

The user reported installing the prior IPA through SideStore; this update has not been verified on a physical device. There is no database migration/reset/reimport, and the saved snapshot is not rewritten on load. Update using the existing signing identity/bundle identifier rather than uninstalling. HealthKit configuration is unchanged.

## Previous validated source

Source 3350c07 passes 92 Foundation tests on Windows/macOS and 19 native tests with Xcode. The unsigned device archive and optional-HealthKit compilation also pass. The results below refer to that previous source, not the pending inventory update.

## Previous checks — November 30, 2026 (Asia/Kolkata)

| Check | Actual result | Evidence |
|---|---|---|
| Foundation suite, Windows Docker Swift 6.2.4 |92 executed, 92 passed, 0 failures, 0 skipped|3350c07; ignored build/core-tests.log|
| Final macOS Foundation suite and Apple targets |92 Foundation tests pass; app and tests compile/launch|[46318282412](https://github.com/MeezaUni/openMeal/actions/runs/46318282412), 3350c07|
| JSON schemas/examples |11 documents pass 7 Draft 2020-12 schemas|9 opt-in examples +2 UI fixtures; Python 3.14/jsonschema 4.26.0|
| Deterministic project / native syntax / whitespace |Pass|79 project objects; syntax parsing alone does not establish SDK compatibility|
| Final native workflow |19 executed, 19 passed, 0 failed, 0 skipped|[46318282412](https://github.com/MeezaUni/openMeal/actions/runs/46318282412), 3350c07:13 integration +6 UI|
| Final Release archive / optional HealthKit compilation |Pass; artifact downloaded and inspected|[46318282043](https://github.com/MeezaUni/openMeal/actions/runs/46318282043), 3350c07|
| Signing, installation and physical-device behavior |Not run|Requires suitable Apple provisioning and a physical iPhone|

Core suites: Accounting 34, BatchAssignment 5, Containers 8, Documents 24, EndToEnd 1, Images 2, Planning 11, Shopping 7. The official Linux image is swift:6.2.4-noble, digest sha256:576698469fd3cf95b2abdeb91a7571d3afcd91806c87283dd01d564803554c0f. macOS CI independently reruns the package before building Apple targets. Test tools are development dependencies only.

## Accounting and interoperability coverage

Tests cover Decimal units and explicit conversions; unknown nutrition/stock; FEFO/manual allocation; durable purchase/preparation/consumption retries; atomic rollback/overdraw; weighed/partial consumption; waste/spoilage; reconciliation/storage; safe and dependent reversals; historical nutrition/recipe snapshots; multiple containers/meal allocation; unique batch requirements; calendar/DST/time zones; quiet-hour reminder limits; persisted timer deadlines; missing-day statistics; revision/reference/version conflicts; atomic/no-op imports; privacy context; portable catalogue/pantry/recipe exports; full backup/restore; stale shopping previews; and protected historical/undo/photo-alias references.

The domain end-to-end scenario imports a dated plan, calculates shortages, purchases stock, prepares measured-yield food once, logs portions and weight separately, records waste, reconciles, revises the plan without changing actual history, exports context, backs up/restores and retries operations without duplicate deductions.

New pantry coverage preserves unknown original quantities/dates/prices for opening balances, distinguishes them from purchases, persists receipts through restore, corrects metadata without changing stock, and blocks unsafe dependent undo. Shopping coverage includes unscheduled reserves, explicit preference units, whole-package Decimal rounding, optional stores/currency-specific estimates, archived staples, unknown-stock warnings and expense-private price removal. All 9 examples decode with the real engine; older v1 data without preferences remains valid.

## Native coverage

The 13 Apple integration cases verify SwiftData save/reopen/rollback/save failure/corrupt-payload retention; strict/exact numeric input; optional cooking ingredients; bulk reconciliation; image backup round trips/unsafe names; trend calculations; named containers; and reload of opening balances/shopping preferences.

The 6 UI flows verify:

- Actual preparation uses 3 of 6 eggs; eating 0.5 of 2 portions leaves 1.5 prepared portions and 3 raw eggs.
- Five tabs, ingredient/water entry and Settings navigation.
- Import schedule/nutrition preview and explicit confirmation.
- Invalid-save draft preservation and recovery.
- Accessibility-XXXL navigation.
- A manually entered 350g pantry reserve with a 500g package shows both exact shortage and purchase suggestion before explicit application.

Native validation uses Xcode 26.2 on macOS 26.7.2, iPhone 16 Pro/iOS 26.5 simulator, serial test-without-building and bounded timeouts. The test step allows 20 minutes for cold startup, execution and result finalization; individual limits remain 180 seconds, cooking 240, with a 40-minute job cap. Artifacts retain xcresult, exported summary/attachments/logs and light/dark screenshots for 14 days. Screenshots/recordings were inspected for the observed navigation, validation and cooking/retained-stock screens. They do not establish full accessibility or physical-device acceptance.

## Independent review and precision regressions

Read-only independent review covered pantry/shopping additions since79bc011 and the subsequent precision fixes. It found one Important defect: converting a 360g package at60g per piece through a rounded reciprocal produced5.999… count, doubling a six-count purchase and its price. Regression tests fail before the fix and pass afterward. An additional explicit3g/ml,3 pieces/ml bridge exposed intermediate-division residue. Conversion now retains numerator/denominator factors through the selected route and divides at the destination; no epsilon suppresses genuine shortages.

Independent current-source execution confirms360g and0.36kg →6 count;9tsp →3tbsp; six-count shortage →6 count/80INR; genuine tiny excess →12 count/160INR; and the chained1g →1 count/80INR case. Both reproduced defects are confirmed resolved at3350c07, with no open Critical/Important/Minor findings in that scoped review. Saved historical values are not recomputed.

## Build artifact

Final-source artifact: unsigned-device-NOT-INSTALLABLE, run46318282043, source 3350c07efb43060bdbff56b1cdeb9fef840fb6ce. Downloaded file: build/unsigned-3350c07/openMeal-UNSIGNED-NONINSTALLABLE.ipa.

- Size: 1,130,258 bytes.
- Bundle: app.openmeal.personal; version 0.1.0 (1); minimum iOS 18.0.
- Platform: arm64/iPhoneOS, verified from Info.plist and Mach-O header.
- No provisioning profile, signature resources or LC_CODE_SIGNATURE command.
- SHA256: `4463a3870a7713eaacf2a637d244ff70e033d1681315f6b7ef9bd18496fcf00d`.

The IPA requires suitable Apple signing before installation. Its artifact retention is 7 days; rerun the manual workflow afterward. Optional HealthKit code compiles separately and is not packaged in the default entitlement-free IPA. The signed workflow has not been dispatched and no signing secrets were configured.

## Previous failures and remaining gates

Earlier native failures were diagnosed and fixed: simulator architecture mismatch, observable-store initialization order, editor banner placement, an unsupported XCTest predicate, keyboard/scroll targeting, a combined accessibility row, nested switch targeting and fixed-swipe visibility. Run3350c07 verifies all 19 cases together. A prior run completed all 19 cases but exceeded its15-minute step during post-test collection; the20-minute budget permits collection without weakening test limits/assertions. Failed/timed-out runs remain in GitHub history and are not labelled green CI.

Final 3350c07 workflow succeeds, including all test execution and result collection. Files picker/import/export/restore UI, real permission/background behavior, camera, physical HealthKit, VoiceOver/Reduce Motion, larger-data performance and the complete native/device acceptance scenario remain unverified. See KNOWN_LIMITATIONS.md. No release/deployment was published. Public examples are explicitly opt-in demonstrations and never seed the production database.


The final downloaded xcresult summary (build/ci-final-3350c07/test-summary.json) reports Passed:19 passed,0 failed,0 skipped,0 expected failures. Final shopping, retained-stock, navigation and earlier validation/large-text screenshots were inspected. The handoff commit updates documentation only; tested application/core/project/workflow code remains3350c07.

## Import fingerprint portability

A read-only local replay of the existing import receipt reconstructed exact known Decimal values while retaining original raw shape/unknowns. It confirmed equivalent Apple/Linux Foundation JSON writers can emit different raw numeric representations. Duplicate comparison now keeps a byte-equality fast path and otherwise requires exact decoded model equality plus strict raw JSON structure, UTF-8 strings/keys, array order and Boolean-versus-number identity. Stored fingerprints are not rewritten. Seven synthetic regressions pass; the private original-import replay and revision2 preservation checks pass. No private historical JSON was written to the repository.
