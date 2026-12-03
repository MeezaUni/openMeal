# Progress

## December 3: everyday usability — verified

Version **0.5.0 (6)** simplifies meals, eaten dates, partial servings, one-cook swaps, recipes and pantry navigation. Core169, full native68(52integration+16UI),18JSON/nine schemas and125-object project pass. [Full native47156405293](https://github.com/MeezaUni/openMeal/actions/runs/47156405293) verifies7fc2623. Final source **f8dd06d** adds clearer empty-day wording and vertical date/history actions at accessibility sizes. [Final related57 checks](https://github.com/MeezaUni/openMeal/actions/runs/47169224461) pass52integration+5UI with0failed/skipped; the other11 unchanged UI cases passed in the full run. Final screenshots inspected:visible Change date, correct eaten day, no-food message and complete largest-text calendar label. [Final archive47163837643](https://github.com/MeezaUni/openMeal/actions/runs/47163837643) passes Release/optional-HealthKit compilation/packaging. IPA1,553,077bytes, SHA2567669eb66934978d5dd2aea310bdaf25126e870da04f60206443c1f0f1effc8f5, in Desktop openMeal-friendly-update-2026-12-03. No data/schema/import/photo changes or phone reset/reimport. Physical SideStore update/device permissions remain unverified. Exact scope and failed/runner attempts are retained in docs/VALIDATION_REPORT.md.

## December 3: dates eaten and session replacements — verified

Version0.4.0(5) adds editable eaten days without changing inventory/nutrition and one-preparation ingredient replacements without editing saved recipes. Root cause was grouping prepared-food intake by the time it was logged. Date-only intake requires reader/store3; legacy1/2 data and fingerprints remain supported. No phone data/reset/reimport/private export edits. Local and macOS169 core tests pass; [native43 selected tests](https://github.com/MeezaUni/openMeal/actions/runs/47095052543) and [archive](https://github.com/MeezaUni/openMeal/actions/runs/47094916627) pass. First full run51/53 exposed a fixture status error and a real row hit-target conflict; corrected flows and affected cooking regression pass. See docs/VALIDATION_REPORT.md for the exact scope, checksums and physical-device limits.

## Inventory stock compatibility fix — verified source 7fdb242

Confirmed before production changes: pantry imports retain `status: "active"`, but the Pantry list, grocery forecast and cooking selected only literal `available`; ingredient detail listed all matching lots. A read-only engine reproduction showed the same 5,000 g estimated lot works when only status changes to `available`. Estimated confidence and SwiftUI publication were not the root cause.

The fix introduces shared read-only stock rules supporting `available` and legacy `active`. Exact, estimated and unknown quantities remain distinct; status strings and all stored payload/history stay unchanged. No migration, reset or reimport. Pantry and detail share formatting, forecasts and cooking share eligibility/conversion rules, and expiry/reconciliation recognize the alias. Version 0.1.1 (2) retains bundle ID `app.openmeal.personal`.

Verified source: **7fdb2425f2a090f46791fb3aaad3ac4e9c702576**. All **101 Foundation tests pass locally and on macOS**. [Native46375189397](https://github.com/MeezaUni/openMeal/actions/runs/46375189397) passes **22 native tests:15 integration +7 UI**, 0 failures/skips. The new real import-refresh case passes, and its inspected screenshot shows `≈5,000 g in stock`. The Apple persistence case verifies byte-identical saved payload/generation on loading existing active inventory. New core coverage includes actual import/backup/retry/undo, mixed-status FEFO, unknown quantities, unit groups and direct conversions. Native syntax, 12 JSON documents/7 schemas, deterministic 81-object project and whitespace checks pass.

[Unsigned46375203643](https://github.com/MeezaUni/openMeal/actions/runs/46375203643) passes Release archive, separate optional-HealthKit compilation and packaging. Inspected IPA: 1,140,830 bytes, version0.1.1(2), arm64/iPhoneOS, minimum iOS18, same bundle ID, no embedded profile/signature resources/LC_CODE_SIGNATURE. SHA256: `586e99eb1bad2c41dc7651a7458ea4da3e9965505bed1c236977c925ba5cee59`. Desktop copy: `C:/Users/MAK/Desktop/openMeal-stock-fix.ipa`; previous IPA retained. Update through the existing SideStore identity without uninstall/reset/reimport. Previous device installation was reported successful by the user; this update has not been physically verified. No release/signing secrets/HealthKit configuration changed. See docs/INVENTORY_STOCK_FIX.md for diagnosis and evidence.

## Previously verified application code

Tested source: **3350c07efb43060bdbff56b1cdeb9fef840fb6ce**.

- **92 Foundation tests pass locally and on macOS**, 0 failures/skips. Accounting34, BatchAssignment5, Containers8, Documents24, EndToEnd1, Images2, Planning11, Shopping7.
- **19 native cases pass:13 Apple integration +6 UI**, 0 failures/skips. [Native46318282412](https://github.com/MeezaUni/openMeal/actions/runs/46318282412) succeeds, including compilation, simulator execution and result collection.
- All9 examples +2 synthetic UI fixtures validate 7 schemas. Deterministic Xcode project generation (79 objects), native syntax and whitespace checks pass.
- [Unsigned46318282043](https://github.com/MeezaUni/openMeal/actions/runs/46318282043) succeeds: Release arm64/iPhoneOS archive, separate optional-HealthKit compilation and packaging. Downloaded build/unsigned-3350c07/openMeal-UNSIGNED-NONINSTALLABLE.ipa is 1,130,258 bytes, version0.1.0(1), minimum iOS 18.0. No provisioning profile/signature resources/LC_CODE_SIGNATURE. SHA256:4463a3870a7713eaacf2a637d244ff70e033d1681315f6b7ef9bd18496fcf00d.
- Read-only independent review covers the pantry/shopping additions and precision fixes. Both reproduced conversion-boundary defects are independently confirmed resolved, with no open Critical/Important/Minor findings in that scoped review.

The current handoff update changes documentation only. Rebuild/retest if application, core, project or workflow files change. No signed export, physical iPhone installation or device-only behavior has been verified.

## Architecture

Swift 6, pure Foundation OpenMealCore, SwiftUI/SwiftData/Charts/Photos/notifications and optional HealthKit adapters; iOS 18 minimum. One versioned atomic SwiftData aggregate, autosave off, validate/save before publishing and rollback on failure. Decimal accounting, explicit units/IANA zones, immutable actual snapshots and durable receipts/undo. Unknown remains unknown. No backend/account/embedded AI/telemetry/runtime third-party libraries or copied openGym assets/code. Production starts empty.

## Phase evidence and remaining gates

| Phase | Implemented | Verification / remaining gate |
|---|---|---|
|0 Inspection/architecture|Independent repository, reference/license/environment inspection, design/data/accounting contracts|Inspection and architecture documented.|
|1 Native foundation|Xcode project, five tabs, atomic store, profile/settings/errors, CI|Apple compilation/launch, persistence/rollback and navigation/recovery tests pass.|
|2 Pantry/accounting|Definitions/lots/purchases/opening balances, metadata correction, FEFO/manual allocation, confidence, reconciliation, storage, waste/spoilage/undo, photos/filters|34 accounting tests and Apple persistence/bulk-reconcile cases pass; full camera/manual form acceptance remains.|
|3 Recipes/nutrition|Decimal conversion, partial/sourced nutrition, editable recipes/steps/yield/equipment/safety, archive/favorites/search, snapshots|Core history/conversion tests pass; native cooking saves actual quantities. Full editor/device acceptance remains.|
|4 Plans/JSON|Dated plans/revisions/manual schedules, activation/archive,7 schemas/9 examples, portable exports and preview|24 document tests,11 schema documents and native schedule/nutrition review/confirmation pass. Files picker remains unverified.|
|5 Today/cooking|Active plan/targets/tasks, actual editing, checks, persisted timers, separate preparation/eating|Native3-of6 eggs preparation,0.5-of2 consumption,1.5 prepared remainder and3 raw remainder pass. Background timer delivery remains.|
|6 Batches/shopping|Named/weighted containers, multi-container meals, reviewed7-day forecasts/reserves, package/store/price suggestions, manual items/purchases/sharing|Containers8, BatchAssignment5, Shopping7; Apple container persistence and350g/500g native editor/preview/apply pass. Full native container/purchase UI remains.|
|7 Logs/statistics|Food/snacks/water/weight/waist, date ranges/trends/averages, planned versus actual/spending/waste|Core statistics, Apple trend and native water/navigation tests pass. Full chart/data editing remains.|
|8 Reminders/Health|Bounded categories/quiet hours/deep links, persisted timers, optional owned-record sync/correction and latest weight read|Planning11 and optional capability compilation pass. Permissions, delivery and physical HealthKit unverified.|
|9 Context/backup|Privacy preview/export, receipts/history, photo packages, atomic replace restore|Core round trips and Apple image/persistence/unsafe-package cases pass. Full Files/share/restore UI remains.|
|10 Polish/accessibility|Native grouped layout/light/dark, photos/thumb cache/original icon, scalable fonts/controls, keyboard dismissal, photo cleanup|Actual screenshots/recordings inspected; accessibility-XXXL navigation passes. VoiceOver/Reduce Motion/performance/device checks remain.|
|11 Build/signing|Deterministic project, macOS simulator CI, unsigned and protected manual signed pipelines, guides|Final-source native validation/archive/optional-HealthKit compile pass. Signing/installation unverified.|
|12 End-to-end/release|Purchase→prepare→consume→waste→reconcile→revision→context→backup/restore|Domain E2E passes; native cooking/import/shopping flows pass. Complete native/device acceptance and release remain open.|

## Review and precision resolution

Opening balances remain adjustments, preserve unknown original quantities/dates/prices and use durable retry/undo snapshots. Lot-details corrections do not change quantities. Shopping suggestions retain explicit stores, distinguish exact shortages from packages, include unscheduled reserves, reject stale previews and remove private prices from context.

Independent review reproduced360g at60g/piece becoming5.999… count via a rounded reciprocal, incorrectly doubling an exact purchase/price. A chained3g/ml plus3 pieces/ml path exposed intermediate-division residue. Conversion now carries numerator/denominator factors through the selected route and divides once at its destination. Regressions verify exact6-count/80INR and1-count/80INR packages,9tsp→3tbsp, and a genuine tiny excess that still needs12count/160INR. Saved historical values are not recomputed. Both defects are independently confirmed resolved.

Native test corrections target the nested switch and reveal virtualized rows with bounded directional scrolling; exact numeric assertions remain. A20-minute test step covers cold startup/result finalization while retaining180-second individual limits (cooking240) and40-minute job cap. Earlier failed/timed-out runs remain in GitHub history; current final-source workflow is green.

## Handoff and next gates

See PROJECT_SUMMARY, VALIDATION_REPORT, KNOWN_LIMITATIONS, USER_GUIDE, BUILD_AND_SIGNING, INSTALLATION_GUIDE, JSON_SCHEMA and CHATGPT_HANDOFF under docs.

The final native summary and screenshots are retained in ignored build/ci-final-3350c07. The exported summary confirms19 passed,0 failed,0 skipped,0 expected failures. The final shopping screenshot was inspected. This handoff updates Markdown only; application/core/project/workflow files match tested source 3350c07 exactly.

1. Installation requires suitable Apple signing/profile/device; the IPA is explicitly labelled unsigned/non-installable. No signing secrets or signed distribution were configured.
2. Verify Files import/export/restore, permissions/background notifications/timers, camera, VoiceOver/Reduce Motion, larger data and the complete physical-device scenario before personal-use readiness.
3. Rerun appropriate checks and rebuild artifacts after future application/core/project/workflow changes.

This evidence does not mark all 13 product phases verified. Documented metadata/Health/recovery scope limits remain. No release/deployment was published.

## Preparation workflow — December 1 final handoff

Verified source `dcaff59019656c28ce412a31cb2f22b93b900fd0`; application/core/tests/schemas/project match `d3cbfa7e7320d247a155c4d2d7146799db29e3ce`. Final [native run](https://github.com/MeezaUni/openMeal/actions/runs/46518902473) succeeds: 137 core tests and all 31 native cases (22 integration, 9 UI), zero failures/skips/expected failures, macOS 15.8.2 ARM / Xcode 26.2 / iOS 26.2 simulator. Completed-task chronology/detail/undo and estimated-stock screenshots were inspected. All 14 public JSON documents / 7 schemas, deterministic 89-object project, syntax, UTF-8 and whitespace checks pass. Independent scoped review has no open Critical/Important findings.

[Unsigned archive](https://github.com/MeezaUni/openMeal/actions/runs/46518908423) succeeds, including separate optional-HealthKit compilation. Inspected package: 0.2.0 (3), app.openmeal.personal, arm64/iPhoneOS, iOS 18 minimum, 1,308,538 bytes, SHA256 `350571786d3670bd445a925c7982d548d4fbaf1173bf2f2634f110f08b8b1807`. Unsigned/no profile/no signature command; SideStore must sign. No private export or UI fixture is bundled. Final copies: `C:/Users/MAK/Desktop/openMeal-preparation-workflow.ipa` and `C:/Users/MAK/Desktop/openMeal-revision-2/openMeal-preparation-workflow.ipa`. Old user IPA files are preserved.

Private supplied-backup regression: 1 passed, including revision-1 receipt replay, revision-2 preview/apply, exact preservation of inventory/photos/purchases/history/settings, same 28 meal IDs/dates/times/recipe IDs, retained completed tasks, repeat import no-op and backup roundtrip. Four new marinade recipes/planned requirements create no actual stock. Inputs unchanged. Personal JSON, marinade reference, nutrition/stock report, evidence and update guide remain outside Git at `C:/Users/MAK/Desktop/openMeal-revision-2`.

Safe order: back up photos/data externally, update existing app with same SideStore identity/bundle ID without uninstall/reset, import only the main revision-2 JSON, undo the preserved accidental tandoori completion, then confirm actual preparation. Never reimport pantry or downgrade a store using new features. Future phone edits may cause safe conflicts; never force replacement. Bread 400 g clarification does not rewrite its erroneous saved count lot; it is excluded. Lemons are whole and juice yield must be measured. Nutrition remains partial, with no claim that configured targets are met. Generic seafood defrost is a physical task marker; one lot cannot model simultaneous storage locations. Physical iPhone update/HealthKit remains unverified.

All implementation-plan steps are complete. Final handoff is documentation-only; no extra build is needed for prose changes. Detailed actual evidence and historical failures/cancellations are in docs/VALIDATION_REPORT.md. No release, signing-secret or HealthKit capability changes were made.


## Reconciliation0.3.0 — final verified handoff

Tested source `3bbb05720a1ae0fe37b626cdfd38564dc19b5859` (app/core/project byte-identical b82e731). [Native](https://github.com/MeezaUni/openMeal/actions/runs/46564110192) succeeds162 core +43 native (32 integration,11 UI),0 failures/skips/expected failures; macOS15.8.2 ARM/Xcode26.2/iOS26.2. [Unsigned archive](https://github.com/MeezaUni/openMeal/actions/runs/46564114654) succeeds Release +optionalHealthKit compile+packaging. Inspected final IPA0.3.0(4),same bundle,arm64/iOS18minimum,1,433,562bytes,SHA256 `456cfc1e3da2492243a866ef7bb2a137ce3c605fb4e7eb4533ddd3807c242d6f`,unsigned/no profile/signature/private fixtures. Final files at Desktop/openMeal-reconciliation plus Desktop/openMeal-reconciled.ipa; old user IPAs preserved.

Sixteen public documents/nine schemas, nine actual private documents,105-object deterministic project, syntax/UTF-8/whitespace pass. Private supplied-export scenario1 passes engine reconciliation/preservation/retry/backup and disposable defrost→cook→eat→safeundo. All45 JPEGs copied unchanged, IDs/mappings retained. Initial43-case native run had3 invalidfixture/label assertions; corrected exactfixtures smoke1 passes and final43 pass. Schema real-backup fingerprint bound/nestedplan corrected. Independent scoped review has no open Critical/Important findings. All plan steps complete; only final handoff prose remains, with no code retest needed for docs-only edits.

No live app data/reset performed, no private database/photos/purchases committed/uploaded/bundled. User chooses one: guarded in-place reconciliation JSON with preview/explicit confirm OR full reconciled photo-backup restore after explicit replacement confirmation. Reset unnecessary. Do not import old pantry or reference components. Already prepared chicken stays completed; spoiled batter is waste; no consumption fabricated. Current remaining whole lemons require measurement and prawns require storage confirmation. Nutrition estimates meet their reported calculation status, not guaranteed maintenance/deficit; trace salt/blend sodium incomplete. Raw seafood source-lot physical portion details remain notes/allocations rather than separate measured-lot tracking. Physical iPhone update/photo/notification/HealthKit behavior unverified. Guides/reports/evidence/private source inputs remain external/ignored. See docs/VALIDATION_REPORT.md.
