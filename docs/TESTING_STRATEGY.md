# Testing and evidence

Meaningful domain tests run continuously with the official Swift6.2.4 Linux compiler in Docker on Windows; Apple-only adapters/UI cannot be validated by that compiler. Native CI uses macOS/Xcode and a clean iPhone simulator. Real iPhone/signing/HealthKit checks are tracked separately. Write each behavior test before implementation, run RED where dependencies/toolchain permit, then GREEN and the integrated suite. Dependency/compiler errors are not called a passing or functional failing test.

## Core contracts

Test Decimal conversions and unresolved density/count/basis; unknown nutrients; exact serving/yield ratios; FEFO and manual lot allocations; idempotent purchases/preparation/consumption after serialization; overdraw rollback; equal/unequal/weighted portions; raw versus prepared waste; reconciliation; safe/blocked reversals; date-specific schedule/time zones/DST; deterministic reminder limits and quiet hours; timer pause/resume/deadline after relaunch; statistics missing-day semantics; privacy controls; input/version/reference/revision conflicts; import no-op and rollback; complete backup/restore round trips.

## Native contracts

In-memory SwiftData tests verify durable save-before-publish, relaunch, malformed-store handling, failed commit rollback, restore preview/confirmation and image package round trips. The current UI suite exercises five tabs, ingredient/water entry, Settings, import review/confirmation, actual cooking/partial consumption, validation recovery, accessibility-XXXL navigation and pantry-reserve/package suggestions. Purchase/rollback and trend calculations are covered by Apple integration tests; a full manual recipe/plan, shopping purchase, chart editing and Files/restore UI scenario remains an acceptance gate. Capture actual simulator screenshots (light/dark/large text). Check VoiceOver, Reduce Motion, denial of permissions and background timers. Do not label source-level inspection as runtime accessibility verification.

## Required integrated scenario

Fresh aggregate → ingredients → dated plan import/shortage preview → purchase → actual batch preparation → partial consumption → remainder consumption → external snack → waste → reconcile → higher plan revision preserving history → privacy context export → backup → clean restore. Check stock/ledger/nutrients, image manifests, operation receipts, repeat/import idempotency and exact failure rollback. Real user data is never used as a test fixture automatically.

Report exact environment, commands, executed/pass/fail/skip counts, CI URLs/artifact names if a run exists, and device-only checks not performed. Pending CI is not a success. A built app or unsigned IPA is not an installation test.

UI execution is bounded through xcodebuild timeouts. The longer cooking flow allows240 seconds, including the initial cold simulator launch; other flows default to180 seconds. Apple documents per-test [executionTimeAllowance](https://developer.apple.com/documentation/xctest/xctestcase/executiontimeallowance) and its interaction with test-plan/CLI limits. This is a hang guard, not a performance claim. The scroll helper dismisses an open keyboard using the app's visible Done typing action before dragging content; it never swipes blindly over the numeric keyboard.


Run46312327661 executes all13 integration and6 UI tests successfully, but its15-minute step expires during xcodebuild result finalization. The log shows about4m34s before integration tests start and9m24s of UI execution on that runner. The step now allows20 minutes for startup/execution/finalization, while individual test limits remain180 seconds (cooking240) and the job remains capped at40 minutes. This changes CI collection time, not test assertions or application behavior.


After consumption, target-aware scrolling toward the top reveals the virtualized Remaining portions row before asserting its value. A single full-screen swipe was intermittent: run46314468306 retained the batch but left that row offscreen. The test keeps the exact1.5 prepared-portion and3 raw-egg assertions. The shopping test targets the nested native UISwitch, checks value1, then enters reserve/package fields.


Conversion/package boundaries test360g and0.36kg at60g per piece → exactly6 count, and9tsp → exactly3tbsp. A scheduled6-count shortage with a360g/80INR package must suggest6 count/80INR; a real quantity just above6 must suggest12 count/160INR. Reverse conversion divides by the recorded factor rather than multiplying by a pre-rounded reciprocal. No epsilon hides real shortages, and historical saved nutrition is not recomputed.


An explicit chained bridge (3g/ml,3 pieces/ml) also checks1g → exactly1 piece and one package/80INR. Conversion carries numerator/denominator factors through the selected path and divides only at the destination, preventing intermediate reciprocal residue. The regression fails3 assertions before this extension and passes afterward. Full local suite:92 tests.

## Inventory compatibility regression

The `active` status regression was reproduced before production changes and core tests were run red before the shared read-time fix. At7fdb242 all101 Foundation tests and22 Apple cases (15 integration +7 UI) pass. Coverage includes imported estimated stock, exact/unknown/empty quantities, mixed lots and units, FEFO/forecasting/cooking, saved-payload preservation and returning to an already visible Pantry after confirming import. The stock screenshot was inspected. See INVENTORY_STOCK_FIX.md and VALIDATION_REPORT.md for actual evidence.

## Manual date and replacement regression scope

Native workflow dispatch accepts `scope=full` (default) or `dates-and-swaps`. The focused choice still runs all core tests and all native integration tests, then the two date UI flows, replacement cancellation/save flow and the existing preparation/partial-consumption UI regression. Automatic push/PR runs always use full. Report the actual selection and any earlier full-run failures; a focused success is not a claim that every UI test was rerun.
