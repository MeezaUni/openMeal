# openMeal Implementation Plan

**Goal:** implement the user's independent offline native nutrition utility with a tested accounting/import core and honest device-readiness reporting.

**Architecture:** Foundation domain aggregate with Decimal math and immutable historical snapshots; atomic SwiftData adapter; SwiftUI feature screens. **Spec:** user-supplied 43-section product specification (2026-11-29). **Execution:** proceed autonomously per the user's execution rules. The user subsequently authorized committing/pushing codex/native-foundation and CI fixes; see AGENTS.md.

## Global constraints

Swift/SwiftUI/SwiftData, iOS 18 minimum. Offline/no backend/no embedded AI/no account/no telemetry. No fabricated nutrition. Unknown quantities remain unknown. No stock deduction before confirmed preparation; consumption distinct. No duplicate deductions or silent negative stock. Preserve history. Examples opt-in. Do not modify openGym.

## Approaches

Use domain value types plus one atomic SwiftData snapshot for reliable personal-scale transactions. Normalized per-entity SwiftData was considered; it adds migration and cross-entity synchronization complexity before data volume warrants it. Pure JSON file persistence was rejected as the production adapter because SwiftData is required. Native SwiftUI was explicitly chosen by the user; hybrid/web alternatives are excluded.

## Review focus

- Duplicate taps/import retries after restart must be no-ops, while reused IDs with changed input must conflict.
- Unknown stock/nutrients must not become usable known stock or zero nutrition.
- Plan/recipe edits and reversals must preserve prepared/consumed history and dependent ledger operations.
- Mixed units, raw/cooked nutrition and travel dates must require explicit conversions and valid IANA zones.
- Failed persistence/import/restore must leave the original state and photo references intact.

## Ordered tasks and acceptance

- [ ] Phase 0: inspect empty openMeal, openGym design/license, Erhu workflow, Windows/Docker/credentials. Document architecture/contracts, invariants, build limitations and acceptance gates.
- [ ] Phase 1: package, native Xcode project, five tabs, SwiftData save-before-publish, settings, profile, native errors; simulator/unit/UI CI and unsigned/signed build paths. Acceptance: actual macOS app build and launch evidence, not just generated files.
- [ ] Phase 2: Decimal units and FEFO ledger; purchases, reconcile, usage, transfers, waste/reversal, persisted receipts. RED tests: duplicate purchase, overdraw rollback, unknown stock, dependent reversal, incompatible units. GREEN real Swift tests. Wire pantry forms/photos.
- [ ] Phase 3: recipe CRUD/revisions, raw/cooked nutrition completeness and unit conversions. RED tests: 23g protein/100g yields46/200g, missing nutrient unknown, no piece/mass conversion without serving weight. GREEN tests and native forms.
- [ ] Phase 4: six document envelopes, schemas, parser/preview/apply/revision conflict handling. RED tests: malformed/stale/unknown units/missing refs/duplicate import/conflicting consumed revisions. GREEN round trips of all examples. Manual planning/edit/duplicate/swap/reschedule.
- [ ] Phase 5: Today, meal details, cooking checklist/timestamp timers, actual usage, commit preparation then separate partial consumption. RED tests: opening does not mutate, repeated completion idempotent, actual quantities update nutrition, historical snapshot stable. Native UI tests and background timer check.
- [ ] Phase 6: weighed/unequal batches, leftovers, FEFO forecasts and shopping/purchase forms. RED tests: batch consumes raw once, partial consume/waste/share, no negative portions, prepared stock offsets requirements once, purchase once. GREEN tests.
- [ ] Phase 7: quick food/snack/water/weight/waist logging, Charts date filters, planned versus actual. RED tests: external foods no pantry change, missing measurements omitted, corrected records reflected. Native flow tests.
- [ ] Phase 8: deterministic reminder planner + native permissions/cancellation/deep links; optional HealthKit adapter, durable sample IDs/corrections. RED tests: pending limit, revision dedup, timer deadlines across background. Device-only entitlement checks explicitly unverified until signed device run.
- [ ] Phase 9: context privacy preview/export; complete backup/package including photos; replace restore preview, validate then commit. RED tests: round trip, invalid references, traversal, corrupt/missing images and rollback. GREEN domain and Apple persistence tests.
- [ ] Phase 10: compact native design tokens, SF Symbols/photos, accessibility labels/Dynamic Type/Reduce Motion/44pt controls. Acceptance: running app light/dark/screenshots + navigation checks on simulator/device; source review alone is not completion.
- [ ] Phase 11: documented Xcode26.2/macOS26 CI, actual unit/integration/UI results and artifacts; unsigned device app/IPA distinguished from installable signed IPA; secrets-only signing. No remote run until authorized push.
- [ ] Phase 12: full purchase→prepare→partial consume→waste→reconcile→revision→context→backup/restore scenario with durable idempotency and nutrition/ledger assertions. Document actual counts, blockers and unverified device behavior. No false complete/readiness claim.

Each implementation task writes a meaningful test before behavior, runs RED where the local toolchain permits, then GREEN. Integration owner reruns all Swift tests and schema validation. Workers may handle disjoint files only against the published Models.swift and interfaces above; reviewers inspect integration. Native Apple tests run in authorized macOS CI while independent domain work continues.
