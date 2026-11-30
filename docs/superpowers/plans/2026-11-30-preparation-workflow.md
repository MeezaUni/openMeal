# Preparation Workflow Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans task-by-task; read the design and preserve the user's supplied execution scope.

**Goal:** Safe recipe revision, raw marinade portion accounting, explicit reversible tasks and useful partial nutrition.
**Architecture:** Existing Codable aggregate / atomic SwiftData save-before-publish and Decimal ledger. Optional additions preserve legacy fingerprints; reader2 protects new semantics.
**Tech Stack:** Swift6, Foundation, SwiftUI, SwiftData, Python schema tooling, Xcode CI.
**Spec:** docs/superpowers/specs/2026-11-30-preparation-workflow-design.md and user's detailed request.

## Global constraints
Never modify supplied exports, reset data, seed actual inventory, overwrite photos or publish private data. No guessed count weights/densities/product labels. Existing dates/menu/IDs remain authoritative. No raw deduction before explicit confirmation. No eating raw marinated food.

## Review focus
Dependent undo after raw-batch cooking must reject until downstream operations reversed. Existing import fingerprints must remain valid after optional fields. Completed legacy tasks with no receipt must never manufacture inventory. Mixed known/unknown nutrition must display a subtotal without calling it a complete total. Old readers must reject new batch semantics.

- [x] 1. Record read-only inspection, hashes and unresolved bread/produce/completion facts. Validate export with actual restore engine; preserve input hashes.
- [x] 2. Add optional model interfaces and RED regressions for raw stage and task history. Implement atomic raw marinade creation, named portion splitting, batch-input cooking and safe undo. Run core tests RED/GREEN.
- [x] 3. Add independent known nutrient subtotals and sourced line references; preserve complete values/history semantics. Tests for unknown/mismatch/scaling/known zero and daily aggregation.
- [x] 4. Extend transactional importer, reader version, schema descriptions/properties and synthetic examples. Revisions retain local photos/completed tasks; reject forged completion/cycles/invalid links. Legacy + duplicate import tests.
- [x] 5. Task detail/explicit actions, chronological Today/Plan visibility, notification task routes, marinade portion actual weights/storage and daily cooking inputs. Human-readable timers and per-serving nutrition. Native UI/persistence tests.
- [x] 6. Generate private revision2 and reports from authoritative database, with actual reference sources and quantity constraints; validate using importer and unchanged photos/lots/receipts/purchases/settings. Repeat import no-op. No personal fixture in Git.
- [x] 7. Full core/schema/native build/UI checks, read-only code review, authorized push and macOS CI to completion; inspect IPA with same bundle ID, produce safe update instructions and actual results/limitations.
