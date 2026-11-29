# Validation evidence

The native app builds and launches, and the last completed simulator run passes all17 native tests. The expanded19-test run passes18 cases, with one shopping UI interaction failure now diagnosed. The unsigned archive and separate optional-HealthKit compile pass. No signed export or physical iPhone verification has occurred.

## Current checks — November30,2026 (Asia/Kolkata)

| Check | Actual result | Source/evidence |
|---|---|---|
| Foundation suite, Windows Docker Swift6.2.4 |90 executed,90 passed,0 failures,0 skipped|e6beb18; ignored build/core-tests.log|
| JSON schemas/examples |11 documents pass7 Draft2020-12 schemas|9 opt-in examples +2 UI fixtures; Python3.14/jsonschema4.26.0|
| Project generation / native syntax / whitespace |Pass|79 deterministic project objects; syntax parsing does not establish SDK type checking|
| Xcode26.2 native app + tests |17 executed,17 passed,0 failed,0 skipped|1bb03e9; [native46302645805](https://github.com/MeezaUni/openMeal/actions/runs/46302645805)|
| Expanded Apple suite |19 executed;18 pass,1 UI case fails (2 assertions),0 skipped|e6beb18; [native46304174691](https://github.com/MeezaUni/openMeal/actions/runs/46304174691)|
| Release device archive + optional HealthKit compile |Pass|10bc473; [46312327673](https://github.com/MeezaUni/openMeal/actions/runs/46312327673)|
| Signing, installation, physical HealthKit/notifications/camera |Not run|Requires suitable Apple provisioning and a physical iPhone|

The official Linux image is swift:6.2.4-noble, digest sha256:576698469fd3cf95b2abdeb91a7571d3afcd91806c87283dd01d564803554c0f. Core suites:Accounting33, BatchAssignment5, Containers8, Documents24, EndToEnd1, Images2, Planning11, Shopping6. macOS CI independently reruns the same package before building Apple targets. No runtime third-party dependency is introduced by test tools.

## What the tests establish

Domain coverage includes Decimal units/explicit conversions; unknown nutrition/stock; FEFO/manual lot allocation; durable purchase/preparation/consumption retries; rollback/overdraw; weighed/partial consumption; waste/spoilage; reconciliation/storage; safe and dependent reversals; historical nutrition/recipe snapshots; multiple containers/meal allocation; unique batch requirements; calendar/DST/time zones; bounded quiet-hour reminders; persisted timer deadlines; missing-day statistics; version/reference/revision conflicts; atomic/no-op imports; privacy context; portable pantry/catalogue/recipe exports; backup/restore; stale shopping preview rejection; and protected historical/undo/photo-alias references.

The integrated domain scenario imports a dated plan, calculates shortages, purchases stock, prepares measured-yield food once, logs portions and weight separately, records waste, reconciles, revises the plan without rewriting actual history, exports context, backs up/restores and retries operations without duplicate deductions.

New pantry tests preserve unknown original quantities/dates/prices for opening balances, distinguish them from purchases, persist receipts through restore, correct metadata without changing stock, and reject unsafe undo after subsequent preparation. New shopping tests verify unscheduled reserves, conversion of explicit preference units, Decimal package rounding, optional stores/currency-specific estimates, archived staples, unknown-stock warnings and removal of private prices from context exports. Existing examples/backups without the optional fields remain valid; all9 examples decode through the real engine.

The12 passing Apple integration tests at1bb03e9 verify SwiftData save/reopen/rollback/save failure/corrupt payload retention; strict/exact numeric input; optional cooking ingredients; bulk reconciliation; photo backup round trips and unsafe names; trend calculations; and named containers. The new13th test passes and verifies native reload of opening balances and shopping preferences.

All5 completed UI flows pass: actual3-of6 eggs preparation followed by eating0.5-of2 portions retains1.5 prepared portions and3 raw eggs; five-tab/ingredient/water/Settings navigation; import schedule/nutrition preview and explicit confirmation; invalid-save draft preservation/recovery; and accessibility-XXXL navigation. The new6th flow edits a350g pantry reserve and500g package, verifies the distinction in preview, then explicitly applies the purchase suggestion. Run46304174691 fails before field entry: XCTest taps the labelled full-row switch at its center, over the text; its nested native switch remains off. The recording and hierarchy confirm value0. The test now targets the nested control and asserts value1 before entering fields; a rerun is required.

## Native evidence and previous failures

Xcode26.2 runs on macos-26 with an iPhone16Pro/iOS26.5 simulator. The build selects the available runtime explicitly, compiles before boot, then runs serial test-without-building with bounded timeouts. Artifacts retain xcresult, exported summary/attachments/logs and light/dark screenshots for14 days.

Early failures were diagnosed and fixed: simulator architecture mismatch, observable-store initialization before all properties existed, editor error-banner placement, an unsupported XCTest hittable predicate, scrolling over a decimal keyboard, and querying a combined accessibility row as standalone text. Run46302645805 validates the resulting cooking/navigation/recovery fixes, including the exact retained-stock assertions. Earlier failed runs remain visible in GitHub history; they are not counted as passing validation.

Actual light/dark Today, Settings, large-text and error screenshots and cooking recordings have been downloaded and inspected. They establish those observed screens only. A green navigation test does not establish full VoiceOver/Reduce Motion acceptance.

## Device packaging and remaining gates

The manual unsigned workflow archives Release for arm64/iPhoneOS, separately compiles the optional HealthKit code without running or packaging it, and produces openMeal-UNSIGNED-NONINSTALLABLE.ipa. That package requires suitable signing before installation. Downloaded10bc473 artifact:1,130,685 bytes, bundle app.openmeal.personal, version0.1.0(1), minimum iOS18.0, arm64/iPhoneOS. ZIP and Mach-O inspection finds no provisioning profile, signature resources or LC_CODE_SIGNATURE command. SHA256:`be6b6525994d71b519c67101f29e6e591bd8c9a1bfb9ec3b87ae5fed45da60cb`. Local path:`build/unsigned-10bc473/openMeal-UNSIGNED-NONINSTALLABLE.ipa`. Artifact retention is7 days. These packaging checks do not establish installability.

Files picker/import/export/restore UI, permission denial, background timers/notification delivery, camera, VoiceOver/Reduce Motion, larger-data performance and the complete native/device acceptance scenario remain unverified. See KNOWN_LIMITATIONS.md for the exact scope boundaries. No release or deployment was published, signing secrets were not configured, and the signed workflow was not dispatched.

The user explicitly authorized committing/pushing codex/native-foundation and routine CI fixes, including opt-in pantry/exam fixtures. Public examples contain synthetic opt-in data with unknown nutrition where no label is supplied; they are never seeded into the production database.


The grounded shopping-switch test fix is running in [46312327661](https://github.com/MeezaUni/openMeal/actions/runs/46312327661), source10bc473. Its new unsigned archive46312327673 passes and has been downloaded/inspected. The switch fix changes UI-test interaction only; application/core source is unchanged from e6beb18. Pending simulator tests are not counted as passing.


Run46312327661 logs all19 native cases passing,0 failed (13 integration +6 UI), including the corrected nested-switch action and exact shopping quantities. The workflow itself fails: its15-minute step times out after XCTest passes, during result finalization. Startup consumes4m34s and the6 UI cases take9m24s. The step is now bounded at20 minutes; per-test limits/assertions are unchanged. A successful workflow rerun is still required; this timed-out run is not described as green CI.


Run46314468306 finishes collection successfully within the expanded step budget, but reports18/19 native cases passing: all13 integration and5/6 UI cases. Shopping editor/350g shortage/500g suggestion passes. Cooking has an intermittent visibility failure: its single downward swipe leaves Remaining portions above the viewport. Recording/hierarchy confirms the batch remains open in its lower sections. Bounded scrolling toward that specific top row replaces the fixed swipe; the1.5 prepared-portion and3 raw-stock assertions are preserved. Application/core source remains unchanged.
