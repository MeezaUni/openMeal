# Inventory stock compatibility fix

## Confirmed cause

The pantry importer and persisted model accept the lot status string `active` unchanged. Before this fix, Pantry list aggregation, shopping forecasts and raw-ingredient allocation accepted only literal `available`. Ingredient detail listed every lot with the ingredient ID, so it could show a 5,000 g lot while the list said `No stock`.

Before production changes, a disposable read-only-mounted Docker reproduction used the real importer, forecasting and cooking engines. With `om-atta`, 5,000 g, estimated, `active`, detail found one lot, the old list filter found none, forecast availability was zero with a 75 g shortage, and preparation failed. Changing only status to `available` produced availability 5,000 g, zero shortage, an estimated-stock warning, and successful preparation leaving 4,925 g. Estimated confidence was supported; the literal status filter caused the discrepancy. A fresh import reproduced it without SwiftUI caching.

## Behavior and preservation

`InventoryStock` centralizes read-only availability, quantity conversion and aggregation. Both `available` and legacy `active` are usable, with case/whitespace tolerance. Other statuses remain stored and visible in lot history but do not supply usable stock. Prepared-batch lifecycle rules are unchanged.

| Usable stock | Summary |
|---|---|
| Exact 5,000 g | `5,000 g in stock` |
| Estimated 5,000 g | `≈5,000 g in stock` |
| Unknown quantity | `Quantity unknown` |
| No lots, empty known lots or excluded statuses | `No stock` |

Multiple compatible known lots add after explicit conversion. Any estimated contribution makes that combined amount approximate. Additional unknown lots remain labelled, never assumed zero or allocated to cooking. Missing conversion metadata leaves separate visible unit groups and a forecasting warning; those quantities cannot offset demand in another unit. Cooking converts directly from the lot unit to the recipe unit, preserving existing FEFO/manual-selection behavior.

Pantry and ingredient detail use the same summary and formatter. Forecasting, cooking choices/allocation, reconciliation and expiry screens/reminders share status/quantity eligibility. The existing save-before-publish observable store remains unchanged.

There is no database/schema migration, data normalization, reset or reimport. Stored status strings, original/remaining quantities, confidence, import fingerprints, recipes, plans, meals and accounting history remain unchanged on load. Existing imported stock becomes visible as soon as the updated app reads it. Bundle ID remains `app.openmeal.personal`; version increases to 0.1.1 (2).

## Regression evidence

New core regressions were first run against the old implementation: imported active stock and mixed-status FEFO failed as expected. After implementation, all 101 core tests pass locally (Swift 6.2.4, Windows Docker), with zero failures. One new reminder-test expectation initially omitted the existing `openmeal.` identifier prefix; correcting the expectation required no production change.

The nine added core cases cover actual import/backup/duplicate retry/prepare/undo without rewriting records; mixed active/available FEFO and no second raw deduction on eating; exact/estimated/unknown quantities; multiple converted lots; unknown allocation rollback; inactive/empty lots and alias preservation; unavailable conversions; direct recipe-unit conversion; and expiry eligibility.

Two added Apple integration cases verify all requested display strings and opening an existing SwiftData snapshot with byte-identical payload/generation and preserved plans/recipes/meals. A new UI flow first displays `No stock`, confirms an actual pantry import, returns to the existing Pantry view and verifies `≈5,000 g in stock` in both list and detail without restarting the app.

Local native syntax parsing, 12 JSON documents against 7 schemas, deterministic 81-object Xcode project generation and whitespace checks pass. The macOS core suite, Apple compilation and simulator execution all pass in [native run46375189397](https://github.com/MeezaUni/openMeal/actions/runs/46375189397). The downloaded xcresult summary reports 22 executed/passed, 0 failed, 0 skipped, 0 expected failures: 15 Apple integration and 7 UI tests. The actual import-refresh case passes in 30.725 seconds. Its screenshot was inspected and shows Whole wheat atta with `≈5,000 g in stock`; the test also asserts the matching ingredient-detail summary. Results/logs/attachments are retained locally in `build/ci-stock-7fdb242`. Source: `7fdb2425f2a090f46791fb3aaad3ac4e9c702576`.

[Unsigned run46375203643](https://github.com/MeezaUni/openMeal/actions/runs/46375203643) passes Release archive, separate optional-HealthKit compilation and packaging. Downloaded IPA inspection confirms arm64/iPhoneOS, iOS18 minimum, `app.openmeal.personal`, version0.1.1(2), 1,140,830 bytes, no embedded profile/signature resources or Mach-O code-signature command. SHA256: `586e99eb1bad2c41dc7651a7458ea4da3e9965505bed1c236977c925ba5cee59`. Local Desktop copy: `C:/Users/MAK/Desktop/openMeal-stock-fix.ipa`; the prior `openMeal.ipa` was preserved. SideStore must sign this package before installation.

A read-only reviewer reported no Critical/Important finding in its interim review and identified a locale-dependent UI assertion; the UI test now explicitly launches in en_US. Its final review was interrupted by service quota, so a completed independent review is not claimed.

The user reported installing the previous IPA through SideStore. This update's physical-device installation and behavior remain unverified. Update the existing app with the same signing identity/bundle ID; do not uninstall, reset or reimport to apply the fix. No release was published and HealthKit configuration is unchanged.
