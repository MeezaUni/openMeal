# Validation evidence

Status: native Xcode build and simulator launch pass; all12 native integration tests pass. One of3 UI tests still fails and its correction awaits rerun. Not yet declared ready for personal use.

## Local checks — 2026-11-29

- Environment: Windows11 host, official `swift:6.2.4-noble` Linux Docker compiler, x86_64, image digest `sha256:576698469fd3cf95b2abdeb91a7571d3afcd91806c87283dd01d564803554c0f`.
- Stable read-only source snapshot copied inside the container before `swift test`; **76 tests executed, 76 passed, 0 failed, 0 skipped**. Suites: Accounting27, BatchAssignment5, Documents22, Container8, EndToEnd1, Planning10, Shopping3. Full local output: ignored `build/core-tests.log`. An earlier snapshot command omitted the examples directory and failed that fixture test; copying the fixtures resolved the test-environment error.
- Python3.14 with jsonschema4.26.0: **8 example files plus2 synthetic UI fixture documents validate against 7 Draft2020-12 schemas**. The actual Swift DocumentTests also decode/validate/apply or restore all supplied examples.
- Native Swift source passes frontend syntax parsing under Swift6.2.4. This is **not** Apple-framework type checking or an iOS build.
- Deterministic Xcode project generation succeeds using Python standard library. It is checked again in macOS CI.

## Behavior exercised

Decimal unit bridges, unresolved conversions, raw/cooked basis, unknown nutrients, FEFO/manual lots, exact purchase/preparation/consumption receipts across serialization, insufficient-stock rollback, weighed-thirds precision, raw and prepared waste/sharing, reconciliation, storage transfers, freeze/defrost reversal, protected dependent reversal, historical lot references after complete undo, historical nutrition immutability, multi-meal batch assignment, one preparation per imported batch requirement and re-preparation after undo, schema/type/date/reference/revision errors, payload/schema agreement, duplicate imports, immutable actual history, privacy export, backup round trips, timestamp fractions, DST gaps/repeats, timer pause/deadlines, reminder limits/quiet hours/timer priority, forecasts without mutation, planned versus actual statistics and omission of missing measurements.

The integrated scenario imports a dated plan, previews shortages, purchases ingredients, prepares measured-yield food once, consumes portions and weight separately, records waste, reconciles stock, revises the plan while preserving ledger/actuals, exports context, backs up/restores and retries operations without duplicate deductions.

## Review corrections

Independent review identified and prompted fixes for a direct batch-transfer write bypassing receipts, historical lot references after undo, assignment of leftovers to later scheduled meals, stable lot-waste operation IDs, simulator environment-variable scoping, explicit Debug testability, freeze/defrost date snapshots, and stale notification refresh ordering. Targeted independent checks confirmed historical-lot validation and freeze/defrost reversals. Further tests caught subsecond timestamp truncation and Decimal residual stock. No claim relies solely on a file existing.

## Apple checks

Run [46292230412](https://github.com/MeezaUni/openMeal/actions/runs/46292230412), Xcode26.2/iPhone16Pro simulator: native build succeeds. **12 XCTest integration tests pass, 0 failures/skips** (persistence/reopen/rollback/save failure, strict/exact input, optional actual ingredients, reconciliation, image package safety and containers). **3 UI tests executed:2 pass,1 fails two assertions**. Five-tab ingredient/water/Settings and large-text navigation pass. The validation/recovery test finds its error but its visibility check and corrected-save assertion fail. The error inset is being moved inside editor navigation content and UI queries scoped to the visible editor; the rerun remains required.

Actual light/dark app screenshots and Settings/large-text attachments have been retrieved and inspected. Permissions/backgrounding, signed/unsigned archives, IPA installation and HealthKit physical-device behavior remain unverified. See KNOWN_LIMITATIONS.md for remaining scope gaps.

## Publication and CI

The user explicitly authorized committing/pushing `codex/native-foundation` and subsequent CI fixes after reviewing the publication request, including opt-in pantry/exam fixtures in the existing public repository. No deployment or release publication is included. Initial commit 24df912 was pushed. Native validation run [46290146223](https://github.com/MeezaUni/openMeal/actions/runs/46290146223) passed macOS domain/schema checks, then failed the app simulator build because Debug compiled x86_64 while the package was built for active arm64 only. Debug now selects the active architecture; a rerun is required.

Run [46291584135](https://github.com/MeezaUni/openMeal/actions/runs/46291584135) passed all68 macOS domain tests and the example checks, then exposed `self used before all stored properties initialized` in the observable SwiftData adapter. Startup now loads and validates local values before assigning its stored properties. The corrected run [46292230412](https://github.com/MeezaUni/openMeal/actions/runs/46292230412) is in progress on8ac0b7b.

The latest local suite adds eight named-container conservation/idempotency/undo tests and document regressions for undone waste/purchases in weekly context, unique dated targets and valid measurement units. Native test sources now include12 persistence/input/container tests and three UI flows; execution remains pending.

Run46294760519 successfully rebuilt the app and passed72 macOS core tests. Its UI step exceeded the earlier run's duration and was cancelled for diagnostic collection; no result is inferred. Latest local76-test suite additionally covers reviewed/stale shopping forecasts and imports both UI fixtures together without creating purchase history. The fourth native UI test is authored but not yet executed.
