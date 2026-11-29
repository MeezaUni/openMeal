# Progress

Repository: MeezaUni/openMeal. Branch: codex/native-foundation. Independent native iOS18+ project; adjacent openGym source is unchanged by this work. The user has explicitly authorized commits, pushes and CI fixes on this branch, including opt-in pantry/exam fixtures. No release, deployment or signing-secret changes are authorized.

## Current evidence

- Latest local Swift6.2.4 Docker suite: **83 executed,83 passed,0 failures,0 skips**. Accounting29, BatchAssignment5, Containers8, Documents24, EndToEnd1, Images2, Planning11, Shopping3.
- Python/jsonschema: all8 examples and2 synthetic UI fixtures pass7 schemas. Deterministic project generation and native syntax parsing pass.
- Xcode26.2 builds and launches the app in an iPhone16Pro/iOS26.5 simulator. All12 Apple persistence/input tests repeatedly pass.
- Last completed native run46295918017 (9d25166): **16 tests executed,15 passed,1 failed,0 skipped**. All12 integration and3/4 UI tests pass. Validation/recovery now passes. Cooking saves edited actual3-of6 eggs, then its test overscrolls the consumption button while the decimal keyboard is open. The recording was inspected. A native Done typing action and smaller direction-aware drag address this.
- Current native run46297884597 (2ff37fc): all78 macOS core tests, schemas, app/test compilation and simulator boot pass;5 UI flows are running. Do not infer their result.
- Unsigned device run46295918184 (9d25166): Release archive, separate optional-HealthKit compile and IPA packaging pass. Downloaded arm64/iPhoneOS IPA is1,010,841 bytes, version0.1.0(1), iOS18.0+, without profile/signature. SHA256:affd7f6131b5c29b5ec27792d20a255152e20ea20b65b9842befbc8765ee81d8. Local file:build/unsigned-device/openMeal-UNSIGNED-NONINSTALLABLE.ipa. It is not installable without suitable signing.

## Architecture and inspection

Swift6; pure Foundation OpenMealCore; SwiftUI/SwiftData/Charts/Photos/notifications and optional HealthKit adapters. Single versioned atomic SwiftData aggregate, autosave disabled, validate/save before publishing and rollback on failure. Decimal accounting and immutable actual snapshots. Unknown remains unknown. No backend/account/embedded AI/telemetry or copied openGym assets/code. iOS18 minimum; explicit IANA date/time zones. See ARCHITECTURE, DATA_MODEL, DECISIONS and BUILD_AND_SIGNING.

Inspected openGym TabBar.jsx/index.css/Plan.jsx and AGPL-3.0 license read-only. Inspected MeezaUni/Erhu-iOS unsigned/re-sign workflows; ad-hoc packaging does not establish HealthKit capability. Host has Windows11, Git/GitHub CLI, Docker, Python, Node and WSL, without host Xcode. Native validation therefore runs on authorized GitHub macOS CI.

## Phases and acceptance

| Phase | Implemented | Actual verification and remaining gate |
|---|---|---|
|0 Inspection/architecture|Independent repository, reference/license/environment inspection, design/data/accounting contracts|Inspection completed; architecture documented.|
|1 Native foundation|Xcode project, five tabs, save-before-publish store, errors/profile/settings, CI|Native build/launch and all12 integration tests pass. Five-tab/navigation and recovery UI tests pass; expanded flows pending.|
|2 Pantry/accounting|Definitions/lots/purchases, FEFO/manual allocation, exact/estimated/unknown stock, reconcile, transfers, waste/spoilage, reversals, photos, filters/sort|Accounting29 core tests pass; Apple purchase/rollback/bulk-reconcile tests pass. New spoilage controls await final native run.|
|3 Recipes/nutrition|Decimal conversion, complete/partial nutrition, editable lines/steps/yield/equipment/safety, archive/favorites/search, historical snapshots|Nutrition/core history tests pass. UI now exposes saved recipes and actual ingredients for prepared food; latest change awaits native build.|
|4 Plans/JSON|Dated schedules, revisions/preview/activation/archive,7 schemas,8 examples, portable exports, schedule/nutrition preview|Documents24 tests and all10 JSON files pass. New import-preview UI test is running; Files picker itself remains unverified.|
|5 Today/cooking|Current plan, targets, actual editing, checks, persistent timers, separate preparation/eating|Native edited-quantity preparation succeeds; complete partial-eating UI assertion is rerunning after interaction fix.|
|6 Batches/shopping|Named/weighted containers, leftovers/multi-container meals, reviewed7-day forecasts, purchase quantities/store grouping/sharing|Containers8, BatchAssignment5 and Shopping3 tests pass; Apple container draft passes. Full native shopping/container-sheet scenario still unverified.|
|7 Logs/statistics|Food/snacks/water/weight/waist, Charts/ranges/trends/averages, planned versus actual/spending/waste|Core statistics and Apple trend tests pass; native ingredient/water/navigation flow passes. Full chart/data editing acceptance remains.|
|8 Reminders/Health|Bounded/coalesced reminders, quiet hours, deep links, timers; opt-in owned-record Health sync/corrections and latest weight read|Planning11 core tests pass; optional capability path compiles. Delivery, permissions and signed-device Health behavior unverified.|
|9 Context/backup|Privacy preview/export, all records/receipts, bounded photo package, validated atomic replace restore|Core round trips and Apple image/persistence/unsafe-package tests pass. Files/share/restore user flows remain unverified.|
|10 Polish/accessibility|Native semantic layout/light/dark, photos/thumb cache, original icon,44pt controls, keyboard dismissal, image management|Actual light/dark/error/Settings screenshots inspected; accessibility-XXXL navigation passes. Images2 protects historical/undo/alias files. VoiceOver/ReduceMotion/performance/device checks remain.|
|11 Build/signing|Deterministic project, macOS simulator CI, unsigned and protected manual signed pipelines, guides|Unsigned archive/IPA and HealthKit compile pass at9d25166. A final-source archive is still needed. No signed installation or release claim.|
|12 End-to-end/release|Integrated purchase→prepare→partial consume→waste→reconcile→revision→context→backup/restore scenario|Domain E2E passes. Native partial-eating/import tests are running; full native/device acceptance remains open.|

## Worktree after2ff37fc

New tested fixes prevent adding INR/AED spending, distinguish spoilage from eating/waste while preserving retries/undo, and suppress archived meal/prep reminders while keeping independent tasks/timers. UI filters archived/active plan content, uses profile-zone calendar dates (including calendar-day duplication), and displays saved recipe/ingredient/photo history. All83 local tests pass; these changes still need commit/push and final native verification. No new schema version or data migration is required.

## Continue from here

1. Finish run46297884597, fetch actual failures/attachments and fix grounded UI issues. Do not remove assertions merely to get green.
2. Commit/push the reviewed83-test worktree and rerun native CI on the exact final source. User authorization already covers this; do not re-ask.
3. Run/download the final-source manual unsigned archive; verify its platform/version/hash. Keep it explicitly non-installable until signed.
4. Update VALIDATION_REPORT/KNOWN_LIMITATIONS and source-level phase evidence with actual results. Native Files/permissions/background/device checks and remaining scope gaps must stay distinct from passed core tests.
5. Signing/physical iPhone testing requires the appropriate Apple credentials/profile/device. No secrets have been introduced or signed workflow dispatched.

Source, examples and docs are implemented; this table does not mark all13 phases verified. Automatic source generation or a green domain suite is not a complete personal-use release.

Run46297884597 completed:78 macOS core tests pass;17 native tests execute,16 pass/1 fail/0 skip. Import preview/confirmation passes, along with the previous3 UI flows and all12 integration tests. The remaining cooking helper dragged over the open decimal keyboard before Prepared portions; recording confirms Done typing is visible. The helper now dismisses that keyboard before searching. Latest83-test source and this interaction fix are ready for final commit/push and validation.

Final local check:83/83 core tests pass. The import preview now supplies a distinct per-meal nutrition map (scaled by scheduled servings, including existing recipes omitted from the file); the UI consumes that map and asserts the estimate disclosure exists. The original recipe-keyed map is preserved. Unknown nutrients remain unknown. This fixes the missing nutrition disclosure observed in the actual import screenshot. No further feature expansion is planned before final native validation/archive.
