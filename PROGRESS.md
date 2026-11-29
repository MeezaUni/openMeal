# Progress

Repository: MeezaUni/openMeal. Branch: codex/native-foundation. Independent native iOS18+ project; adjacent openGym source is unchanged by this work. The user has explicitly authorized commits, pushes and CI fixes on this branch, including opt-in pantry/exam fixtures. No release, deployment or signing-secret changes are authorized.

## Current evidence

- Latest local Swift6.2.4 Docker suite: **90 executed,90 passed,0 failures,0 skips**. Accounting33, BatchAssignment5, Containers8, Documents24, EndToEnd1, Images2, Planning11, Shopping6.
- All9 examples and2 synthetic UI fixtures pass7 JSON schemas. Deterministic project generation, native syntax parsing and git whitespace checks pass.
- Latest completed simulator run [46300052418](https://github.com/MeezaUni/openMeal/actions/runs/46300052418), source79bc011:83 macOS core tests pass; native17 tests execute,16 pass,1 fails,0 skip. All12 Apple persistence/input tests and4/5 UI flows pass.
- The cooking recording confirms actual preparation uses3 of6 eggs and eating0.5 of2 portions leaves1.5 prepared portions. The failing query expected a separate static text inside a combined accessibility row. Stable labels, values and identifiers now expose the numeric result and retained raw stock; the full test must pass before claiming success.
- Latest completed unsigned device run [46300052632](https://github.com/MeezaUni/openMeal/actions/runs/46300052632), source79bc011:Release archive, separate optional-HealthKit compile and IPA packaging pass. Final-source archive/download still required. No signed export or physical-device verification.

## Architecture and inspection

Swift6; pure Foundation OpenMealCore; SwiftUI/SwiftData/Charts/Photos/notifications and optional HealthKit adapters. Single versioned atomic SwiftData aggregate, autosave disabled, validate/save before publishing and rollback on failure. Decimal accounting and immutable actual snapshots. Unknown remains unknown. No backend/account/embedded AI/telemetry or copied openGym assets/code. iOS18 minimum; explicit IANA date/time zones. See ARCHITECTURE, DATA_MODEL, DECISIONS and BUILD_AND_SIGNING.

Inspected openGym TabBar.jsx/index.css/Plan.jsx and AGPL-3.0 license read-only. Inspected MeezaUni/Erhu-iOS unsigned/re-sign workflows; ad-hoc packaging does not establish HealthKit capability. Host has Windows11, Git/GitHub CLI, Docker, Python, Node and WSL, without host Xcode. Native validation therefore runs on authorized GitHub macOS CI.

## Phases and acceptance

| Phase | Implemented | Actual verification and remaining gate |
|---|---|---|
|0 Inspection/architecture|Independent repository, reference/license/environment inspection, design/data/accounting contracts|Inspection completed; architecture documented.|
|1 Native foundation|Xcode project, five tabs, save-before-publish store, errors/profile/settings, CI|Native build/launch and all12 integration tests pass. Five-tab/navigation and recovery UI tests pass; expanded flows pending.|
|2 Pantry/accounting|Definitions/lots/purchases, FEFO/manual allocation, exact/estimated/unknown stock, reconcile, transfers, waste/spoilage, reversals, photos, filters/sort|Accounting33 core tests pass; Apple purchase/rollback/bulk-reconcile tests pass. Spoilage builds on Apple; new existing-stock and lot-detail editors await native verification.|
|3 Recipes/nutrition|Decimal conversion, complete/partial nutrition, editable lines/steps/yield/equipment/safety, archive/favorites/search, historical snapshots|Nutrition/core history tests pass. UI now exposes saved recipes and actual ingredients for prepared food; latest historical snapshot view compiles on Apple.|
|4 Plans/JSON|Dated schedules, revisions/preview/activation/archive,7 schemas,9 examples, portable exports, schedule/nutrition preview|Documents24 tests and all11 JSON files pass. Import-preview and confirmation UI test passes; Files picker itself remains unverified.|
|5 Today/cooking|Current plan, targets, actual editing, checks, persistent timers, separate preparation/eating|Native edited-quantity preparation succeeds; complete partial-eating UI assertion is rerunning after interaction fix.|
|6 Batches/shopping|Named/weighted containers, leftovers/multi-container meals, reviewed7-day forecasts, purchase quantities/store grouping/sharing|Containers8, BatchAssignment5 and Shopping6 tests pass; Apple container draft passes. Full native shopping/container-sheet scenario still unverified.|
|7 Logs/statistics|Food/snacks/water/weight/waist, Charts/ranges/trends/averages, planned versus actual/spending/waste|Core statistics and Apple trend tests pass; native ingredient/water/navigation flow passes. Full chart/data editing acceptance remains.|
|8 Reminders/Health|Bounded/coalesced reminders, quiet hours, deep links, timers; opt-in owned-record Health sync/corrections and latest weight read|Planning11 core tests pass; optional capability path compiles. Delivery, permissions and signed-device Health behavior unverified.|
|9 Context/backup|Privacy preview/export, all records/receipts, bounded photo package, validated atomic replace restore|Core round trips and Apple image/persistence/unsafe-package tests pass. Files/share/restore user flows remain unverified.|
|10 Polish/accessibility|Native semantic layout/light/dark, photos/thumb cache, original icon,44pt controls, keyboard dismissal, image management|Actual light/dark/error/Settings screenshots inspected; accessibility-XXXL navigation passes. Images2 protects historical/undo/alias files. VoiceOver/ReduceMotion/performance/device checks remain.|
|11 Build/signing|Deterministic project, macOS simulator CI, unsigned and protected manual signed pipelines, guides|Unsigned archive/IPA and HealthKit compile pass at9d25166. A final-source archive is still needed. No signed installation or release claim.|
|12 End-to-end/release|Integrated purchase→prepare→partial consume→waste→reconcile→revision→context→backup/restore scenario|Domain E2E passes. Native import passes; final partial-eating assertion is pending; full native/device acceptance remains open.|

## Current changes awaiting native validation

Reversible lot-details editing corrects dates/price/currency/notes without changing stock. Add existing stock records a balance adjustment rather than inventing a purchase, preserves unknown original quantities/dates/prices, persists retry receipts across backup/restore and blocks unsafe undo after food is used. Purchase dates can also be left unknown. Four new accounting tests pass. Stable accessibility values retain exact remaining-portion and raw-stock assertions in the cooking UI test.

## Continue from here

1. Finish current native run46302645805, then push the tested90-test worktree and follow native CI through all6 UI flows; inspect actual failures and recordings before changing behavior/assertions.
2. Dispatch and download the unsigned device archive for the exact final source; verify platform/version/hash and label it non-installable until signed.
3. Record final counts and run URLs in VALIDATION_REPORT and this file. Files/permissions/backgrounding/VoiceOver/Reduce Motion/performance and complete device acceptance remain distinct from automated checks.
4. Signing/physical iPhone testing requires appropriate Apple credentials/profile/device. No secrets were introduced and no signed workflow was dispatched.

Source, examples and guides are implemented. Documented scope gaps remain; this table does not mark all13 phases verified. No release/deployment has been published.


Shopping preferences now provide explicit reserve/package units, whole-package Decimal rounding, optional preferred stores and currency-specific price estimates. Reserves include unscheduled nonarchived staples; prepared food offsets meals first; unknown stock is flagged. Context expense privacy removes package prices. Three new core tests cover these rules and backward-compatible optional fields; a ninth opt-in example validates against all updated schemas. One Apple persistence test and one native editor/preview UI flow were added (13 integration +6 UI authored); actual results are pending. No stock changes occur when generating or applying shopping suggestions.
