# Validation evidence

Status: source implemented and local domain verification passed; first native macOS CI run failed its app build; the corrected run is being prepared. Not yet declared ready for personal use. This report is updated with actual failures/results as they occur.

## Local checks — 2026-11-29

- Environment: Windows11 host, official `swift:6.2.4-noble` Linux Docker compiler, x86_64, image digest `sha256:576698469fd3cf95b2abdeb91a7571d3afcd91806c87283dd01d564803554c0f`.
- Stable read-only source snapshot copied inside the container before `swift test`; **68 tests executed, 68 passed, 0 failed, 0 skipped**. Suites: Accounting27, BatchAssignment4, Documents18, Container8, EndToEnd1, Planning10. Full local output: ignored `build/core-tests.log`.
- Python3.14 with jsonschema4.26.0: **8 example files validate against 7 Draft2020-12 schemas**. The actual Swift DocumentTests also decode/validate/apply or restore all supplied examples.
- Native Swift source passes frontend syntax parsing under Swift6.2.4. This is **not** Apple-framework type checking or an iOS build.
- Deterministic Xcode project generation succeeds using Python standard library. It is checked again in macOS CI.

## Behavior exercised

Decimal unit bridges, unresolved conversions, raw/cooked basis, unknown nutrients, FEFO/manual lots, exact purchase/preparation/consumption receipts across serialization, insufficient-stock rollback, weighed-thirds precision, raw and prepared waste/sharing, reconciliation, storage transfers, freeze/defrost reversal, protected dependent reversal, historical lot references after complete undo, historical nutrition immutability, multi-meal batch assignment, one preparation per imported batch requirement and re-preparation after undo, schema/type/date/reference/revision errors, payload/schema agreement, duplicate imports, immutable actual history, privacy export, backup round trips, timestamp fractions, DST gaps/repeats, timer pause/deadlines, reminder limits/quiet hours/timer priority, forecasts without mutation, planned versus actual statistics and omission of missing measurements.

The integrated scenario imports a dated plan, previews shortages, purchases ingredients, prepares measured-yield food once, consumes portions and weight separately, records waste, reconciles stock, revises the plan while preserving ledger/actuals, exports context, backs up/restores and retries operations without duplicate deductions.

## Review corrections

Independent review identified and prompted fixes for a direct batch-transfer write bypassing receipts, historical lot references after undo, assignment of leftovers to later scheduled meals, stable lot-waste operation IDs, simulator environment-variable scoping, explicit Debug testability, freeze/defrost date snapshots, and stale notification refresh ordering. Targeted independent checks confirmed historical-lot validation and freeze/defrost reversals. Further tests caught subsecond timestamp truncation and Decimal residual stock. No claim relies solely on a file existing.

## Apple checks

The project contains XCTest sources for SwiftData persistence/reopen/rollback/save failure, strict input, optional actual ingredients, bulk reconciliation, image package safety, plus native navigation/logging/accessibility UI flows. **These have not run yet.** Source inspection is not a passing test count.

Native build, SwiftData tests, UI tests, simulator screenshots, permissions/backgrounding, signed/unsigned archives, IPA installation and HealthKit physical-device behavior remain unverified until actual evidence is recorded. See KNOWN_LIMITATIONS.md for scope gaps beyond the initial implementation.

## Publication and CI

The user explicitly authorized committing/pushing `codex/native-foundation` and subsequent CI fixes after reviewing the publication request, including opt-in pantry/exam fixtures in the existing public repository. No deployment or release publication is included. Initial commit 24df912 was pushed. Native validation run [46290146223](https://github.com/MeezaUni/openMeal/actions/runs/46290146223) passed macOS domain/schema checks, then failed the app simulator build because Debug compiled x86_64 while the package was built for active arm64 only. Debug now selects the active architecture; a rerun is required.

The latest local suite adds eight named-container conservation/idempotency/undo tests and document regressions for undone waste/purchases in weekly context, unique dated targets and valid measurement units. Native test sources now include 11 persistence/input/container tests and three UI flows; execution remains pending.
