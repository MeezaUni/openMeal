# Progress

Branch: codex/native-foundation. Remote was empty. User has now authorized commit/push and CI fixes, including the opt-in demo fixtures in the existing public repository. Application not yet ready for personal use.

## Phase 0 — inspection and architecture

Inspected openGym TabBar.jsx, index.css, Plan.jsx/sheets import flow and AGPL-3.0 license read-only. No code/assets copied. Found MeezaUni/Erhu-iOS (without-animated-art branch): ios.yml builds unsigned device application, ad-hoc embeds widget entitlements, packages IPA for external re-signing; this does not validate HealthKit capability. publish-beta.yml publishes artifacts, which openMeal will not do automatically. Windows has Git/GitHub CLI (authenticated), WSL Ubuntu26.04, Docker, Python3.14, Node24; no host Swift/Xcode. Swift6.2.4 Docker compiler is being pulled for domain tests. GitHub macOS26 runner documentation lists Xcode26.2 with simulator runtimes. Selected iOS18 floor and a pure Swift core with atomic SwiftData adapter. Contracts/design/accounting/test strategy established in docs. Phase0 supporting docs are being finalized during implementation.

## Validation gates

Native CI is running under the user's explicit commit/push/CI-fix authorization. No successful simulator launch, device installation or HealthKit test is established yet. Never call Apple-only checks passed from Linux tests.

## Current evidence and continuation

All core source and native feature source, deterministic Xcode project, three CI workflows, seven schemas/eight examples and operational docs are present. Latest stable Docker Swift6.2.4 run: **78/78 tests pass**, no failures/skips; all8 examples plus2 UI fixtures pass schema validation. macOS CI passes all68 domain tests at8ac0b7b. Run46292230412 successfully built and launched the native app: **12/12 native integration tests pass; 2/3 UI tests pass, one validation/recovery UI test fails two assertions**. Its toolbar/error layout is corrected and queued for rerun. Actual light/dark/large-text screenshots have been retrieved. New tested changes support consumption across prepared containers and portable catalogue/pantry/recipe exports. Follow native CI to green; do not stop at source generation.

| Phase | Implemented / files | Actual verification / remaining acceptance |
|---|---|---|
| 0 Inspection/architecture | Independent cloned repo; docs/architecture, models, decisions, design and test contracts; Erhu/openGym inspected read-only | Inspection and architecture complete. Initial signing constraints documented. |
| 1 Native foundation/CI | openMeal/, openMeal.xcodeproj, scripts/generate_project.py, three workflows | Xcode26.2 build and simulator launch pass; all12 persistence/input tests pass; validation/recovery UI fix pending rerun. |
| 2 Pantry/accounting | Models, Measurements, InventoryEngine; Pantry native forms/photos/bulk reconciliation | Accounting27 core tests pass; SwiftData/UI/photo checks pending Apple runner. |
| 3 Recipes/nutrition | Decimal conversion/nutrition engine, recipe snapshots, native recipe editor | Known/unknown/raw-cooked/scale tests pass; rich metadata editor gaps in KNOWN_LIMITATIONS. |
| 4 Plans/JSON | PlanDocuments, seven schemas/eight fixtures, native preview/manual dated planning, portable exports | Documents22 + Images2 tests pass; all8 examples validate in schemas and Swift; native Files/preview UI pending. |
| 5 Today/cooking | Native Today/details/cooking; timestamp timers, actual editing, separate preparation/consumption | Core/E2E tests pass; optional actual-input Apple test unrun; native foreground/background checks pending. |
| 6 Batches/shopping | Partial/weighed food, unique requirement preparation, meal assignment, named containers, reviewed 7-day shopping, grouping/sharing/purchases | Shopping3 + BatchAssignment5 + Container8 + accounting/E2E tests pass, including multi-container meal completion/undo; native container sheet verification pending. |
| 7 Logs/statistics | External-food receipts, water/measurements, Charts/custom range/trends/averages source | Statistics core tests pass; native chart/rendering tests pending. |
| 8 Reminders/Health | Bounded deterministic planner, coalesced native scheduling/deep links, capability-gated owned-record sync | Planning10 tests pass; native permissions/delivery/HealthKit physical-device behavior unverified; activity read UI absent. |
| 9 Context/backup | Privacy export, complete JSON aggregate/receipts, bounded photo FileWrapper package/replace restore | Core round trips/history/privacy and Apple image-package/storage transaction tests pass; native Files UI remains unverified. |
| 10 Polish/accessibility | Semantic fonts/surfaces, compact warnings, camera/photos/thumb cache, Dynamic Type-native controls | Light/dark simulator screenshots retrieved and inspected; large-text navigation UI test passes. VoiceOver/ReduceMotion/performance/device checks remain unverified. |
| 11 Build/signing | macOS26/Xcode26.2 workflow, simulator job, explicit unsigned/signed paths and docs | Authorized branch pushed; two native compiler/configuration failures fixed and rerunning. Unsigned arm64/iPhoneOS IPA and optional HealthKit compile pass in run46295918184; signing/installation remain unverified. |
| 12 End-to-end/release | Integrated domain scenario and fixtures/docs | Domain E2E passes. Full native/device scenario and remaining product gaps prevent release-ready claim. |

Do not mark all phases complete from this table. Status distinguishes implemented source, verified domain behavior and unverified native/device acceptance. On context continuation, read this file, inspect latest CI, fix essential validation failures, then complete remaining source/runtime requirements.

## Current continuation — November 30 local time

Latest local suite:78 tests, zero failures/skips. New ShoppingListPlanner previews the active plan's next7 calendar days, includes prepared food, explicitly replaces reviewed unpurchased rows, preserves unrelated/purchased rows and rejects stale previews. Native shopping now edits quantity/store/category/notes and shares text. Recipe steps and reference yield can be edited. Portable pantry/catalogue/recipe exports round-trip in tests. Two schema-validated synthetic UI fixtures load only into Debug in-memory UI testing, never production data. A fourth UI test exercises actual cooking quantities, partial eating and raw-stock conservation; it awaits CI.

Run46294760519 built successfully but its UI step ran substantially longer than the previous100-second suite; cancellation was requested to preserve diagnostics. The rerun uses explicit execution/step time limits, enumerates visible error banners without a hittability predicate, and exports native screenshots/test summaries. Device-archive workflows were not indexed by GitHub despite being on the default branch; self-file push triggers now register/test the unsigned path, while signed jobs remain gated to manual dispatch. No signing secrets are configured or requested.

Archive evidence: run46295918184 passed for9d25166; downloaded unsigned IPA is arm64/iPhoneOS/iOS18+, with no profile/signature. Run46295918017 has compiled the expanded app/test bundles and is executing4 UI tests. Worktree changes add referenced-photo management/cleanup (Images2 tests pass), preserve all7 nutrient targets and separate Health read/write permission actions; these changes still need native CI. Registration triggers for manual device workflows are being removed now that GitHub has indexed them.

Run46295918017 completed: all76 macOS core tests and12 native integration tests pass;3/4 UI tests pass. Validation/recovery now passes. Cooking saved the edited actual3 eggs, but the test overscrolled the consumption button behind the decimal keyboard. Its recording was inspected; Done typing keyboard actions and a smaller direction-aware scroll helper correct that path. Native suite now has5 UI tests including explicit import-preview confirmation. Pantry/recipe filters, complete nutrient targets, photo management and expanded import details are implemented and awaiting the next native run.
