# Progress

Repository: MeezaUni/openMeal. Branch: codex/native-foundation. Independent native iOS18+ project; adjacent openGym source is unchanged by this work. The user has explicitly authorized commits, pushes and CI fixes on this branch, including opt-in pantry/exam fixtures. No release, deployment or signing-secret changes are authorized.

## Current evidence

- Latest local Swift6.2.4 Docker suite: **90 executed,90 passed,0 failures,0 skips**. Accounting33, BatchAssignment5, Containers8, Documents24, EndToEnd1, Images2, Planning11, Shopping6.
- All9 examples and2 synthetic UI fixtures pass7 JSON schemas. Deterministic project generation, native syntax parsing and git whitespace checks pass.
- Completed native run [46302645805](https://github.com/MeezaUni/openMeal/actions/runs/46302645805), source1bb03e9:87 macOS core tests pass; **17 native tests executed,17 passed,0 failed,0 skipped** (12 integration +5 UI). Actual3-of6 eggs preparation, eating0.5-of2 portions and retained raw3 eggs all pass. Import confirmation, recovery, five-tab/water/Settings and accessibility-XXXL navigation pass.
- Completed unsigned run [46302646271](https://github.com/MeezaUni/openMeal/actions/runs/46302646271), source1bb03e9:Release archive, separate optional-HealthKit compile and packaging pass.
- Latest pushed sourcee6beb18 adds optional shopping preferences, one integration test and one UI test. [Native46304174691](https://github.com/MeezaUni/openMeal/actions/runs/46304174691) completed:90 macOS core tests pass;19 native tests execute,18 pass and1 UI case fails (2 assertions),0 skipped. All13 integration and5/6 UI cases pass. The new shopping test tapped the full-row switch label rather than its nested native control; the recording/hierarchy confirms the toggle stayed off. The test now targets the nested switch and asserts value1 before entering fields. [Unsigned46304174982](https://github.com/MeezaUni/openMeal/actions/runs/46304174982) passes archive, separate optional-HealthKit compile and packaging at the same source. Downloaded build/unsigned-10bc473/openMeal-UNSIGNED-NONINSTALLABLE.ipa is1,130,685 bytes, arm64/iPhoneOS,0.1.0(1), iOS18.0+, without profile/signature/LC_CODE_SIGNATURE. SHA256:be6b6525994d71b519c67101f29e6e591bd8c9a1bfb9ec3b87ae5fed45da60cb.
- No signed export, physical iPhone installation or device-only behavior has been verified.

## Architecture and inspection

Swift6; pure Foundation OpenMealCore; SwiftUI/SwiftData/Charts/Photos/notifications and optional HealthKit adapters. Single versioned atomic SwiftData aggregate, autosave disabled, validate/save before publishing and rollback on failure. Decimal accounting and immutable actual snapshots. Unknown remains unknown. No backend/account/embedded AI/telemetry or copied openGym assets/code. iOS18 minimum; explicit IANA date/time zones. See ARCHITECTURE, DATA_MODEL, DECISIONS and BUILD_AND_SIGNING.

Inspected openGym TabBar.jsx/index.css/Plan.jsx and AGPL-3.0 license read-only. Inspected MeezaUni/Erhu-iOS unsigned/re-sign workflows; ad-hoc packaging does not establish HealthKit capability. Host has Windows11, Git/GitHub CLI, Docker, Python, Node and WSL, without host Xcode. Native validation therefore runs on authorized GitHub macOS CI.

## Phases and acceptance

| Phase | Implemented | Actual verification and remaining gate |
|---|---|---|
|0 Inspection/architecture|Independent repository, reference/license/environment inspection, design/data/accounting contracts|Inspection completed; architecture documented.|
|1 Native foundation|Xcode project, five tabs, save-before-publish store, errors/profile/settings, CI|Native build/launch and all12 integration tests pass. Five-tab/navigation and recovery UI tests pass; expanded flows pending.|
|2 Pantry/accounting|Definitions/lots/purchases, FEFO/manual allocation, exact/estimated/unknown stock, reconcile, transfers, waste/spoilage, reversals, photos, filters/sort|Accounting33 core tests pass; Apple purchase/rollback/bulk-reconcile tests pass. Spoilage, existing-stock and lot-detail editors compile on Apple.|
|3 Recipes/nutrition|Decimal conversion, complete/partial nutrition, editable lines/steps/yield/equipment/safety, archive/favorites/search, historical snapshots|Nutrition/core history tests pass. UI now exposes saved recipes and actual ingredients for prepared food; latest historical snapshot view compiles on Apple.|
|4 Plans/JSON|Dated schedules, revisions/preview/activation/archive,7 schemas,9 examples, portable exports, schedule/nutrition preview|Documents24 tests and all11 JSON files pass. Import-preview and confirmation UI test passes; Files picker itself remains unverified.|
|5 Today/cooking|Current plan, targets, actual editing, checks, persistent timers, separate preparation/eating|Native edited-quantity preparation succeeds; complete partial-eating and retained raw-stock UI assertions pass.|
|6 Batches/shopping|Named/weighted containers, leftovers/multi-container meals, reviewed7-day forecasts, purchase quantities/store grouping/sharing|Containers8, BatchAssignment5 and Shopping6 tests pass; Apple container draft passes. New native shopping editor/preview test is running; full container/purchase UI scenario remains unverified.|
|7 Logs/statistics|Food/snacks/water/weight/waist, Charts/ranges/trends/averages, planned versus actual/spending/waste|Core statistics and Apple trend tests pass; native ingredient/water/navigation flow passes. Full chart/data editing acceptance remains.|
|8 Reminders/Health|Bounded/coalesced reminders, quiet hours, deep links, timers; opt-in owned-record Health sync/corrections and latest weight read|Planning11 core tests pass; optional capability path compiles. Delivery, permissions and signed-device Health behavior unverified.|
|9 Context/backup|Privacy preview/export, all records/receipts, bounded photo package, validated atomic replace restore|Core round trips and Apple image/persistence/unsafe-package tests pass. Files/share/restore user flows remain unverified.|
|10 Polish/accessibility|Native semantic layout/light/dark, photos/thumb cache, original icon,44pt controls, keyboard dismissal, image management|Actual light/dark/error/Settings screenshots inspected; accessibility-XXXL navigation passes. Images2 protects historical/undo/alias files. VoiceOver/ReduceMotion/performance/device checks remain.|
|11 Build/signing|Deterministic project, macOS simulator CI, unsigned and protected manual signed pipelines, guides|Unsigned archive/IPA and separate optional-HealthKit compile pass ate6beb18; the artifact is downloaded. No signed installation or release claim.|
|12 End-to-end/release|Integrated purchase→prepare→partial consume→waste→reconcile→revision→context→backup/restore scenario|Domain E2E passes. Native import and partial-eating/raw-stock assertions pass; full native/device acceptance remains open.|

## Recent changes

Reversible lot-details editing corrects dates/price/currency/notes without changing stock. Add existing stock records a balance adjustment rather than inventing a purchase, preserves unknown original quantities/dates/prices, persists retry receipts across backup/restore and blocks unsafe undo after food is used. Purchase dates can also be left unknown. Four new accounting tests pass. Stable accessibility values retain exact remaining-portion and raw-stock assertions in the cooking UI test.

## Continue from here

1. Push the grounded shopping-switch interaction fix and follow the expanded native suite to completion.
2. The e6beb18 device archive is downloaded and inspected; rebuild only if source changes. It requires suitable signing before installation.
3. Record final counts and run URLs in VALIDATION_REPORT and this file. Files/permissions/backgrounding/VoiceOver/Reduce Motion/performance and complete device acceptance remain distinct from automated checks.
4. Signing/physical iPhone testing requires appropriate Apple credentials/profile/device. No secrets were introduced and no signed workflow was dispatched.

Source, examples and guides are implemented. Documented scope gaps remain; this table does not mark all13 phases verified. No release/deployment has been published.


Shopping preferences now provide explicit reserve/package units, whole-package Decimal rounding, optional preferred stores and currency-specific price estimates. Reserves include unscheduled nonarchived staples; prepared food offsets meals first; unknown stock is flagged. Context expense privacy removes package prices. Three new core tests cover these rules and backward-compatible optional fields; a ninth opt-in example validates against all updated schemas. One Apple persistence test and one native editor/preview UI flow were added (13 integration +6 UI authored); run46304174691 passes the new persistence test but its shopping UI toggle interaction failed; the test fix awaits rerun. No stock changes occur when generating or applying shopping suggestions.


Current rerun: native46312327661 (10bc473), with all19 tests authored. Unsigned46312327673 passes at the same revision; downloaded build/unsigned-10bc473/openMeal-UNSIGNED-NONINSTALLABLE.ipa is1,130,685 bytes, arm64/iPhoneOS,0.1.0(1), iOS18.0+, with no provisioning/profile/signature load command. SHA256:be6b6525994d71b519c67101f29e6e591bd8c9a1bfb9ec3b87ae5fed45da60cb. The test-only fix selects the nested native switch and asserts its enabled value.


Run46312327661 completes all19 native cases successfully (13 integration +6 UI,0 failures), including the shopping-switch fix and350g/500g assertions. The overall workflow fails because its15-minute step expires during xcodebuild finalization: integration starts4m34s after command launch; UI execution takes9m24s. The step budget is now20 minutes; per-test180/240-second limits and40-minute job cap remain. Only workflow/docs change; application/core code is unchanged. Rerun for an actual successful workflow result.


Active workflow rerun: native46314468306 at4bc02a2 (20-minute test step; per-test limits unchanged). Unsigned46314468873 succeeds at the same revision. Downloaded build/unsigned-4bc02a2/openMeal-UNSIGNED-NONINSTALLABLE.ipa is1,130,685 bytes, arm64/iPhoneOS,0.1.0(1), iOS18.0+, with no provisioning profile/signature resources/LC_CODE_SIGNATURE. SHA256:c8576d7b392cdb23482cd5d7f02e7e661c5aea54bced6f8a0a45b087fc714ba0. The only change since the19 passing native cases is workflow/docs. Finish this rerun, download its summary/screenshots, then consolidate evidence docs and push a documentation-only commit (skip redundant CI only if no source/workflow changes). No additional feature changes are planned. Signed export/device verification remain external gates.


Run46314468306 completes collection within the20-minute budget. All90 macOS core tests and13 native integration tests pass;5/6 UI cases pass, including the shopping editor. Cooking intermittently fails only when its single full-screen swipe leaves the virtualized Remaining portions row above the viewport. The retained hierarchy and recording show the batch still open at consumption/waste sections. The test now uses bounded target-aware scrolling toward the top until the row is reachable; numeric1.5/3-stock assertions remain. No application/core code changes. Rerun all native cases after this grounded test fix.


Independent read-only review confirms an important conversion-boundary defect: a360g package at60g/piece becomes5.999… count when conversion multiplies by a pre-rounded1/60 reciprocal, so a6-count shortage suggests two packages/160INR instead of one/80INR. Two new regressions fail with7 assertions before the fix. UnitConverter reverse edges now divide the amount by the original factor. All92 local tests pass (Accounting34, Shopping7; other suites unchanged), including exact360g/0.36kg→6 count,9tsp→3tbsp, one-package price80 and a genuine quantity just above6 that still needs two packages. All11 JSON files validate. No historical snapshots/schema changes. Precision fix awaits reviewer confirmation, push and final native/device rebuild.


Run46316235135 at1953c0c is fully green:90 macOS core tests and19 native cases pass (13 integration +6 UI); xcodebuild reports TEST EXECUTE SUCCEEDED, and all collection/upload steps finish. The target-aware cooking reveal and shopping controls both pass.

The initial reverse-division precision fix also needed to preserve factors across combined explicit bridges: with3g/ml and3 pieces/ml,1g must become exactly1 piece. Dividing an intermediate value then multiplying still leaves0.999… and doubles the price. Three new assertions fail before the path fix. UnitConverter now carries numerator/denominator through the chosen path and divides once at its destination. All92 local tests and11 JSON documents pass; explicit conversions, graph traversal and saved historical snapshots are preserved. The full precision fix is undergoing focused independent review before its final push/native/device builds.
