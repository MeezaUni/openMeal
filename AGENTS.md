# openMeal

Independent native iOS project. Never edit the adjacent openGym checkout. User specification: offline-first, no backend, account, embedded AI, analytics, fabricated nutrition or fake controls.

Use Swift 6, Foundation-only `OpenMealCore` for business rules, SwiftUI/SwiftData for the iOS shell (iOS 18+). Quantities/nutrients/money use Decimal. Unknown is not zero. Schedule times are explicit local dates/times plus IANA time zones. Preserve consumed/prepared history on plan revision. No inventory mutation on scheduling or opening cooking mode.

All committed operations carry stable idempotency IDs. Purchases/preparation/consumption/waste/reversals are ledger operations. Validate a copied state before publishing it. SwiftData commits must succeed before UI state changes; no silent store reset. External meals never deduct pantry. Raw ingredients are deducted on preparation only, never again on batch consumption. FEFO allocation never silently allows insufficient stock.

Read docs/ARCHITECTURE.md and docs/IMPLEMENTATION_PLAN.md, then PROGRESS.md before resuming. Maintain phase evidence and limitations. Do not mark phases verified without their acceptance checks. Never claim macOS compilation, native rendering, signed installation or HealthKit device verification from Linux tests.

The user has explicitly authorized committing/pushing codex/native-foundation to the existing public https://github.com/MeezaUni/openMeal.git and subsequent fixes needed to pass macOS CI, including the opt-in pantry/exam fixtures. This authorization persists across continuations. No deployment/release or signing-secret changes are authorized by that approval. Do not re-ask for routine CI-fix pushes. No destructive reset without confirmation. Keep examples explicit opt-in, never seed personal inventory/targets automatically.

Core tests: `docker run --rm --mount type=bind,source=C:\Users\MAK\Desktop\openGym-main\openMeal,target=/workspace --workdir /workspace swift:6.2.4-noble swift test`. iOS validation uses macOS CI. Windows can validate schemas with scripts/validate_examples.py. Package, examples and UI contracts must remain aligned.

On Windows, always specify UTF-8 when Python reads/writes repository text (`encoding="utf-8"`, or `python -X utf8`). The default cp1252 codec corrupts existing Unicode UI symbols and can multiply corruption on repeated edits. Verify source bytes and existing stock-display tests after text edits.
