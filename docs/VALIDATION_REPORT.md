# Validation evidence

## Everyday usability 0.5.0 — verified December 3, 2026

Version **0.5.0 (6)** puts meals first, exposes **I ate this** and **Change date**, adds readable day navigation/calendar shortcuts and makes **Swap ingredient** explicit for one cooking session. Advanced nutrition, stock and recipe controls remain accessible. Cooking and eating stay separate. No catalogue, inventory, photographs, meal quantities, history, store schema or import formats are rewritten.

- **169 core tests pass**, 0 failures, locally in Swift6.2.4 Docker and on macOS.
- **68 full native tests pass**:52 integration +16 UI, 0 failed/skipped/expected failures in [full run47156405293](https://github.com/MeezaUni/openMeal/actions/runs/47156405293), source7fc2623. Actual environment:macOS26.7.2 ARM, Xcode26.2, iPhone16Pro/iOS26.5. Exported xcresult summary confirms68/68. Screenshots inspected for meals-first Today, visible Change date, corrected eaten day and session replacement stock.
- **18 public JSON documents /9 schemas**, deterministic125-object project and Apple app/test compilation pass. Local extracted production helpers cover partial/weighed intake, durable retries, backup, source readiness and DST date arithmetic. The corrected exact persistence fixture validates and backup-roundtrips. These helper checks do not replace Apple tests or establish a historical RED baseline.
- **57 related native tests pass on final sourcef8dd06d**:all52 integration cases plus5 UI cases in [final regression47169224461](https://github.com/MeezaUni/openMeal/actions/runs/47169224461), 0 failed/skipped/expected failures. Actual environment is again macOS26.7.2 ARM, Xcode26.2, iPhone16Pro/iOS26.5. After the full68-case suite, final changes were limited to empty-day wording and date/history layout at accessibility sizes. The rerun covers every affected primary path:existing Log date correction, selecting a past date before logging, direct meal eating/cancellation/date correction, partial servings and largest-text navigation. The other11 UI cases were not repeated after these final presentation changes; their unchanged flows passed in the full suite.
- Inspected final screenshots show **No food logged for this day**, the visible **Change date** control, correct calendar grouping, and the full calendar-button label at accessibility XXXL. The label wraps at that size; it is no longer truncated. This is not a claim of complete VoiceOver/device accessibility verification.
- [Final archive47163837643](https://github.com/MeezaUni/openMeal/actions/runs/47163837643) passes Release archive, separate optional-HealthKit compilation and unsigned packaging at the same sourcef8dd06d.

Final IPA audit: **1,553,077bytes**, version**0.5.0(6)**, `app.openmeal.personal`, arm64/iPhoneOS, iOS18minimum. No embedded provisioning profile, signing resources, Mach-O code-signature command or private database/photo exports. SHA256:`7669eb66934978d5dd2aea310bdaf25126e870da04f60206443c1f0f1effc8f5`. SideStore must sign it using the existing identity. Update over the installed app; no uninstall, reset or reimport is required. No phone data was modified automatically. Physical iPhone update, device permissions/HealthKit, Files flow and full VoiceOver/Reduce Motion acceptance remain unverified.

Earlier attempts are retained as evidence:the first compile exposed a duplicate Undo presentation, corrected before final archives. Two ARM attempts could not acquire hosted runners. Intel47149107422 hit its20-minute overall step limit after9 UI passes; two integration fixture setups lacked a synthetic nutrition source. The source label was corrected and its exact fixture validated/backup-roundtripped locally; the full ARM rerun passes both cases and all16 UI cases. The Intel shopping interruption coincided with timeout/screenshot cleanup, and passes in the full ARM rerun. Intel-only overall budgets are now35minutes for tests/60minutes for the job; individual180/240-second allowances and assertions are unchanged. No production validation was relaxed. Interim focused runs were cancelled when superseded by the final layout fixes; they are not presented as final passes. Final-source Intel47163849043 passed all52 integration tests but its UI runner failed before any screen case started (AX loaded notification timeout; exported summary52passes/1runnererror). The same source passes57/57 on ARM in47169224461; no application assertions or validation were relaxed for that infrastructure failure.

## Dates eaten and one-session replacements 0.4.0 — verified December 3, 2026

Application/core/project source `668a1853039120f06f353bfa3bf537182acc3e9a` is byte-identical to native-tested `31aa130d792770a6dc0f074127b1d09dede5af56`; the latter adds only a manual regression-scope choice. Later documentation changes do not change the tested app.

- **169 core tests pass**, 0 failures, locally in Swift6.2.4 Docker and again on macOS.
- **43 selected native tests pass**, 0 failures/skips/expected failures: all39 SwiftData/integration cases plus4 UI flows (edit existing eaten date, select a past date before consuming, cancel/confirm a session replacement, original preparation/partial-eating accounting).
- The initial full native run47090775751 passed51/53 (all39 integration and12/14 UI). It exposed a pending-fixture status error and a real SwiftUI Form tap conflict between replacement and the lot picker. Both were corrected; the focused43-case rerun verifies both failed flows and the affected existing cooking flow. The other10 UI cases were not repeated after the row-style fix. Automatic native CI still runs the full suite; focused scope is manual only.
- **18 public JSON documents /9 schemas pass**, along with the deterministic115-object project, native compilation, syntax and whitespace checks.
- [Native regression run](https://github.com/MeezaUni/openMeal/actions/runs/47095052543) passes on macOS26.7.2 ARM, Xcode26.2, iPhone16Pro/iOS26.5 simulator. Inspected screenshots show the same synthetic food moved to December2 and substitute stock500→450ml; the original six eggs and saved recipe remain unchanged. Source-only and mixed source/fresh nutrition match actual preparation.
- [Device archive](https://github.com/MeezaUni/openMeal/actions/runs/47094916627) passes Release archive, separate optional-HealthKit compilation and unsigned packaging.

Final IPA: **1,481,604bytes**, version**0.4.0(5)**, `app.openmeal.personal`, arm64/iPhoneOS, iOS18minimum, no embedded profile, signing resources or Mach-O code-signature command. SHA256: `1edaecc3ac3728d1a5f4aa93e76897fb68fe2e009567087c9a99cd64de0cef2b`. The package contains no private database/photo exports. SideStore must sign using the existing identity; no reset or import is needed. No physical iPhone update or HealthKit synchronization is claimed. New date-only records require reader/store3; older1/2 data remains readable, but do not downgrade after saving dated intake.

## Reconciliation0.3.0 — verified December1,2026

Tested repository source `3bbb05720a1ae0fe37b626cdfd38564dc19b5859`; application/core/project are byte-identical to `b82e731ed1fdc9205b7510cf85048e5d5ecf68b8`. The later commit corrects synthetic test fixtures and schemas/documentation. Subsequent handoff-only prose changes do not change the tested application.

| Check | Actual result |
|---|---|
| Foundation | 162 passed,0 failures locally Swift6.2.4 Docker and on macOS |
| Native integration | 32 passed,0 failures |
| Simulator UI | 11 passed,0 failures |
| Combined native summary | 43 passed,0 failed/skipped/expected failures |
| Public contracts | 16 JSON examples/fixtures,9 schemas passed |
| Actual private generated documents | 9 schema validations passed |
| Private supplied-export engine scenario | 1 passed,0 failures; preview/apply/retry/restore and defrost→cook→eat→undo on a copy |
| Corrected native-fixture smoke scenario | 1 passed locally before rerunning CI |
| Project/source | Deterministic105-object project, native syntax, UTF-8 and whitespace passed |
| Device build | Release archive, separate optional-HealthKit compilation and unsigned packaging passed |
| Real photo bytes | All45 JPEGs validated locally and copied unchanged;43 ingredient mappings retained |

[Native46564110192](https://github.com/MeezaUni/openMeal/actions/runs/46564110192) succeeds on macOS15.8.2 ARM, pinned Xcode26.2, iPhone16Pro/iOS26.2 simulator. Inspected screenshots show separate photo archive controls and corrected `Bread · 400 g in stock` after explicit reconciliation. The new native persistence scenario verifies preview without mutation, save/relaunch/retry, defrost, cooking and separate eating without second raw deduction. Six photo persistence tests cover clean combined restore, mappings/bytes/relaunch, old-backup-as-photos-only, conflicts/corruption and failed-save rollback. No native tests are skipped.

[Unsigned46564114654](https://github.com/MeezaUni/openMeal/actions/runs/46564114654) succeeds on the same source. Final IPA: **0.3.0(4)**, `app.openmeal.personal`, arm64/iPhoneOS, minimum iOS18, **1,433,562 bytes**. SHA256 `456cfc1e3da2492243a866ef7bb2a137ce3c605fb4e7eb4533ddd3807c242d6f`. Inspected ZIP/Mach-O has no provisioning profile, signature resources or LC_CODE_SIGNATURE and no private export/fixture files. SideStore must sign it. Only agent-created candidate files were replaced, after checking their prior hash; older user IPA files remain unchanged.

The private regression restores the supplied photo-backup manifest read-only, stages confirmed corrections and historical preparation through engine APIs, and exports the authoritative clean snapshot. It checks stable ingredient/lot/photo identities, valid original purchases/receipts/settings/events, same28 mealIDs/dates/times/planID, and only the requested replacement breakfast recipe associations. It verifies four marinade origins, ten assigned portions, exact once-only deductions, correct storage, zero consumption, explicit spoilage/archive, idempotency and backup roundtrip. A disposable simulation tests defrost/cooking/eating/reversal; none of its consumption is written to the delivered snapshot. Actual photos are checked privately with file hashes/JPEG validation; Apple photo roundtrips use synthetic images so no private photograph reaches CI. Source ZIP and original attachment hashes remain unchanged.

Initial native46560770396 at b82e731 executed43 cases:40 passed,3 failed. Two synthetic fixtures incorrectly mixed gram recipe quantities with a count-based definition before correction; the third expected stock text without its displayed category prefix. Corrected fixtures now exercise a valid count baseline→ingredient/lot grams→recipe/plan revision, with the full observed UI label. All43 pass in the final run; no product behavior was relaxed to hide failures. Actual-file schema validation also found a too-small legacy fingerprint bound and backup-only nested plan schema; both contracts were corrected and all9 generated documents revalidated. These earlier results are not represented as green.

Scoped independent review has no open Critical/Important findings after pending-debit undo dependencies, estimated-conversion confidence, saved prepared-component planning estimates and stale private instruction text were corrected. The unnecessary already-refrigerated thaw task was removed. No live reset, restore, consumption or signing-secret change was performed. Private exports, photo bytes and purchase history are not tracked or bundled.

Physical iPhone SideStore update, Files picker, notifications/background delivery and real-device photo restoration remain unverified. Whole-stock yield and uncertain storage require user measurement/confirmation. Generic food/serving/blend estimates and approximate historical times remain explicitly qualified; trace sodium may be incomplete. One raw lot cannot represent multiple simultaneous physical storage locations. Clean replacement is an explicit alternative, not an automatic merge. See [reconciliation workflow](RECONCILIATION_WORKFLOW.md), [installation](INSTALLATION_GUIDE.md) and [known limitations](KNOWN_LIMITATIONS.md).

## Previous preparation workflow0.2.0 — verified December 1, 2026

Tested repository source: `dcaff59019656c28ce412a31cb2f22b93b900fd0`. Application, core, tests, schemas and Xcode project are byte-identical to `d3cbfa7e7320d247a155c4d2d7146799db29e3ce`; the later commit adds a selectable standard macOS runner and documentation.

| Check | Actual result |
|---|---|
| Foundation tests | 137 passed, 0 failures locally (Swift 6.2.4 Docker) and on macOS |
| Native integration / UI | 22 integration + 9 UI = 31 passed; 0 failed, skipped or expected failures |
| Public JSON | 14 documents against 7 schemas passed |
| Project / source | Deterministic 89-object project, Swift syntax, UTF-8 source audit and whitespace passed |
| Private supplied-export regression | 1 passed locally; no private fixture uploaded or bundled |
| Device archive | Release archive, separate optional-HealthKit compilation and unsigned packaging passed |

[Native run 46518902473](https://github.com/MeezaUni/openMeal/actions/runs/46518902473) completed successfully on macOS 15.8.2 ARM, Xcode 26.2, iPhone 16 Pro / iOS 26.2 simulator. Exported summary reports 31 total, 31 passed, 0 failed/skipped/expected failures. Inspected screenshots show completed tasks retained and sorted at 08:00 then 10:00, and the estimated stock label `≈5,000 g in stock`. Opening a completed task without mutation and explicit undo passed, as did completed-task retention and chronological ordering.

[Unsigned run 46518908423](https://github.com/MeezaUni/openMeal/actions/runs/46518908423) completed successfully on the same source. Inspected IPA: version **0.2.0 (3)**, bundle `app.openmeal.personal`, arm64/iPhoneOS, minimum iOS 18, **1,308,538 bytes**. SHA256: `350571786d3670bd445a925c7982d548d4fbaf1173bf2f2634f110f08b8b1807`. No provisioning profile, signature resources or Mach-O LC_CODE_SIGNATURE, and no private export or UI fixture files. SideStore must sign this package. Existing user IPA files were preserved; agent-created candidate copies were replaced only after checking their prior checksum.

The private regression uses the supplied backup read-only and checks revision-1 duplicate replay, pure revision-2 preview/apply, repeated import no-op and backup roundtrip. Ingredients, lot quantities, photographs/metadata, purchases, transaction receipts, consumption, settings, measurements, water, shopping, batches, events, Health metadata and timers remain unchanged. All 28 meal IDs, recipe associations, dates/times and plan IDs remain; all existing completed tasks are retained exactly. It revises 26 recipes and adds four marinade recipes and four planned requirements, creating zero actual prepared batches. Both input attachment SHA256 hashes remain unchanged. The original revision-1 replay reconstructs writer-portable numeric leaves only in memory; no altered historical document is saved. Private files remain outside Git, CI and the app bundle.

Independent scoped review has no open Critical/Important findings. Regressions cover explicit task actions/reversal, raw portion identity/accounting, partial leftovers, nutrition subtotals, safe revisions, fingerprint portability, persistence and import refresh. The initial native run 46461888409 executed 31 cases with three stock-label encoding failures; UTF-8 corrections fixed them in the final green run. Superseded runs 46513489101, 46516556693 and 46516559653 were cancelled; queued or obsolete runs are not presented as passing final validation. No assertions or test timeouts were weakened for the standard macOS 15 runner fallback.

Physical iPhone update and workflows have not been independently verified. Use the same SideStore signing identity/effective bundle ID without uninstall/reset, then import only the main revision JSON, explicitly undo the retained accidental tandoori completion and confirm preparation only after it actually occurs. Do not reimport the pantry. New-feature saves require reader/store version 2; do not downgrade. See [preparation workflow](PREPARATION_WORKFLOW.md) and [installation guide](INSTALLATION_GUIDE.md).

Nutrition is a calculated **known subtotal**, not a complete daily estimate or proof of target adequacy. Bread's saved 400-count unit is preserved/excluded despite the user's 400 g clarification. Whole lemons do not establish usable juice yield; actual stock debit and edible juice must be measured separately. Missing branded labels and egg/fruit count weights remain unknown. Generic seafood defrost confirmation is a physical task marker; a single lot cannot represent simultaneous storage locations. Photos in a JSON backup are references, so a photo-inclusive backup should be kept outside the app before updating. Future local edits may produce safe import conflicts rather than overwrite actual data.

## Previous inventory update validation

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
