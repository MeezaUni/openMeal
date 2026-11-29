# Validation evidence

Status: native app builds and launches, all12 Apple persistence/input integration tests pass, and an unsigned device archive/IPA has been generated. The latest completed simulator run has16/17 native tests passing; a grounded accessibility-query fix awaits a rerun. This is not yet a signed, device-tested personal-use release.

## Local checks — November30, 2026 (Asia/Kolkata)

- Windows11; official Swift6.2.4 Linux Docker image `swift:6.2.4-noble`, digest `sha256:576698469fd3cf95b2abdeb91a7571d3afcd91806c87283dd01d564803554c0f`.
- Stable copied source/fixture snapshot: **90 tests executed,90 passed,0 failures,0 skips**. Accounting33, BatchAssignment5, Containers8, Documents24, EndToEnd1, Images2, Planning11, Shopping6. Actual output is retained locally in ignored `build/core-tests.log`.
- Python3.14/jsonschema4.26.0: all9 examples and2 synthetic UI fixtures validate against7 Draft2020-12 schemas. Swift tests additionally import the examples and both UI fixtures using the real parser.
- Deterministic Xcode project generation and native Swift frontend syntax parsing pass. Syntax parsing is not Apple SDK type checking.
- An earlier snapshot omitted the examples directory and failed that fixture test; the corrected snapshot includes all fixtures and passes. No product fix was inferred from that environment error.

## Accounting and interoperability coverage

Tests cover Decimal units and explicit conversions; unresolved/count/raw-cooked bases; unknown nutrition; FEFO/manual lot allocation; purchase/preparation/consumption idempotency after reload; insufficient-stock rollback; partial and weighed consumption; raw/prepared waste; reconciliation; freeze/defrost and dependent reversals; historical references after undo; immutable nutrition; named containers with balanced transfers; one meal completed across several containers without changing its primary preparation link; unique imported batch requirements; calendar/DST/time zones; timer deadlines; bounded quiet-hour reminders; missing-day statistics; version/reference/revision conflicts; atomic import and no-op retries; privacy context; full backup round trips; standalone portable pantry/catalogue/recipe exports; seven-calendar-day selected-plan shopping forecasts; stale-preview rejection; and historical/undo/filename-alias photo protection.

The integrated domain scenario imports a dated plan, calculates shortages, purchases stock, prepares measured-yield food once, logs portions and weight separately, records waste, reconciles, revises the plan without rewriting actual history, exports context, backs up/restores and retries operations without duplicate deductions.

## Actual Apple runner evidence

[Run46292230412](https://github.com/MeezaUni/openMeal/actions/runs/46292230412), Xcode26.2/iPhone16Pro simulator: app and test bundles compile; app launches. **12 native XCTest integration tests pass,0 failures/skips.** These exercise SwiftData save/reopen/rollback/save failure, corrupt payload retention, strict/exact numeric input, optional cooking ingredients, bulk reconciliation, image packages and named containers. **3 UI tests ran:2 passed,1 failed two visibility/recovery assertions.** Navigation/ingredient/water/Settings and accessibility-XXXL navigation passed.

[Run46294760519](https://github.com/MeezaUni/openMeal/actions/runs/46294760519), fee6f9d: native rebuild and72 macOS core tests pass. Again all12 integration tests and2 UI tests pass. The error/recovery test fails because XCTest rejects `hittable` as a query predicate key. The extracted screenshot confirms that the moved editor banner and Save are visible. Cancellation was requested during diagnostic collection; the overall run is cancelled, while its completed test output records this selector failure. The selector now enumerates elements and checks `isHittable` directly.

[Run46295918017](https://github.com/MeezaUni/openMeal/actions/runs/46295918017),9d25166: all76 macOS domain tests and schemas pass; app/test bundles compile. Native summary: **16 tests executed,15 passed,1 failed,0 skipped** (all12 integration tests and3/4 UI tests pass). The validation/recovery UI regression is fixed and passes. The cooking UI test saves actual3-of6 eggs successfully, then its full-screen swipe helper overscrolls past the consumption button while the decimal keyboard is open. The retained screen recording confirms this interaction failure. A smaller direction-aware drag and a native Done typing keyboard action now address it. New image management, complete target fields, filters and import-detail UI await the next native run, now with5 UI tests.

Actual light/dark Today screenshots, Settings, large-text and validation-error attachments were downloaded and inspected. The failed banner test retained the draft category and displayed the required-name error with its toolbar accessible. Screenshots prove those observed screens, not full accessibility or device acceptance.

## Device executable and signing boundary

[Run46295918184](https://github.com/MeezaUni/openMeal/actions/runs/46295918184),9d25166: **Release arm64/iPhoneOS archive, separate optional-HealthKit compile and unsigned IPA packaging all pass.** Artifact:`unsigned-device-NOT-INSTALLABLE`.

Downloaded `openMeal-UNSIGNED-NONINSTALLABLE.ipa`:1,010,841 bytes; bundle`app.openmeal.personal`; version0.1.0(1); minimum iOS18.0; arm64 Mach-O. No provisioning profile or signature resources. SHA256:`affd7f6131b5c29b5ec27792d20a255152e20ea20b65b9842befbc8765ee81d8`.

This IPA is not installable until appropriately signed. No signed export, physical iPhone installation, HealthKit authorization/sync, camera permission or background-notification delivery is claimed.

## Remaining acceptance

Rerun the corrected cooking test and all5 UI flows on the final source, fixing observed failures before claiming a fully passing CI run. Verify Files import/export/restore UI, real permission/background behavior, VoiceOver/Reduce Motion and large-dataset performance. Documented scope gaps remain in KNOWN_LIMITATIONS.md. Signing credentials and physical-device testing are external requirements; no release/deployment has been published.

The user explicitly authorized committing/pushing codex/native-foundation and CI fixes, including opt-in pantry/exam fixtures. Initial native CI failures were diagnosed as a simulator architecture mismatch and observable-store initialization order; both are fixed and subsequent native builds succeed. Automatic registration of the previously unindexed manual device workflows succeeded; signed execution remains gated to manual dispatch.

Run46297884597 (2ff37fc) completed: all78 macOS core tests pass, the expanded native code builds, and **17 native tests execute:16 pass,1 fails,0 skip**. All12 integration and4/5 UI tests pass, including explicit import schedule review/confirmation. The cooking test attempted a drag starting over the open decimal keyboard before reaching Prepared portions. Its recording shows the edited3 eggs and visible Done typing action; the helper now uses that action before scrolling. The longer cold-launch cooking case is individually bounded at240 seconds. Latest local83-test source adds mixed-currency spending, spoilage/reversal and archived-reminder regressions; it still needs its final native run.

Latest local83-test run also verifies per-meal preview nutrition for an existing recipe:200g of a synthetic23g-protein/100g ingredient yields46g per two-serving recipe and69g for a three-serving meal. Missing fat remains unknown, and preview leaves state unchanged. The UI now uses this per-meal map rather than the recipe-keyed map.


## Current source awaiting final Apple validation

[Run46300052418](https://github.com/MeezaUni/openMeal/actions/runs/46300052418),79bc011:83 macOS core tests pass;17 native tests execute,16 pass,1 fails,0 skips. All12 integration tests and4/5 UI tests pass. The cooking recording confirms1.5 remaining portions after eating0.5 of2, with actual preparation3 eggs. Its standalone static-text query could not locate the combined accessibility row. Stable semantic labels/values/identifiers now retain numerical assertions for prepared and raw stock. The remaining navigation/raw-stock assertion still needs execution.

Four new local tests (87 total) cover reversible metadata correction and existing pantry balances, including unknown preservation, backup/restore retries, changed-input conflicts and dependent-undo rejection. New native editors await Apple compilation/testing. [Unsigned run46300052632](https://github.com/MeezaUni/openMeal/actions/runs/46300052632) passes archive, optional-HealthKit compilation and packaging at79bc011; the final-source artifact must be regenerated.


Latest local source adds3 shopping preference regressions (90 total). Optional reserve/package/store/price metadata round-trips through backup; package rounding uses Decimal, and unknown stock remains flagged. Nine examples plus2 UI fixtures validate7 schemas. The native suite now authors13 integration and6 UI tests, including persistence/reload of an opening balance and an editor→350g shortage→500g suggestion→apply flow; those new Apple tests have not run yet.
