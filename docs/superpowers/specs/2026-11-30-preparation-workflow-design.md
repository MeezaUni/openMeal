# Recipe, preparation and nutrition workflow design

User-directed implementation, November 30, 2026. Native Swift 6 / iOS18+ remains unchanged. Personal exports are read-only, never committed or bundled. The user specification authorizes implementation without another approval step.

## Confirmed causes
Today task rows mutate completed directly; completed tasks are filtered out and Plan lacks detail/undo. Nutrition complete totals become nil on any missing contribution and UI has no subtotal. Marinades exist in notes while daily recipes repeat raw ingredients; no raw-marinated stage/input link exists. Recipe revision replaces imageID; completed task revision requires exact restatement. Timers render seconds literally.

## Approach
Extend the existing atomic aggregate and ledger rather than a second inventory system. Optional batch stages, recipe batch inputs, named portion IDs and task links preserve old decoding/fingerprints. Raw-marinated stock cannot be eaten. Confirmed preparation deducts raw lots once; cooking deducts raw batch portions and carries saved nutrition; eating uses cooked stock only. Reversals use existing dependent-operation snapshots extended to tasks. Plan requirements create no stock. All stage transitions save before UI publication.

Retain complete nutrition values and add explicitly partial known subtotals. Recipe-line generic references are sourced/labelled fallbacks, never fabricated ingredient densities/count weights or edits to local ingredient definitions. Historical snapshots remain authoritative. Show per recipe/per serving and partial daily totals against targets without claiming adequacy.

Task rows navigate to details. Explicit completion/undo actions are separate. Completed tasks remain visible and chronologically sorted. Defrost tasks show linked food/portion, measured quantity when available, actual storage and transfer guidance; transfers never imply eating.

Revised meal plan uses existing IDs and dates. New dedicated marinade recipes and planned portions only. Preserve all actual records/photos, completed tasks, receipts and purchased shopping rows. Ambiguous bread/whole produce require clarification; no assumed slice weights or yield conversions. Private revision is delivered locally, public examples are synthetic.

## Compatibility and acceptance
Old format1 backups/load paths continue working without reset. New-feature documents require reader2 so old apps reject unsupported batch semantics. New-feature stored state uses version2; current reader supports1 and2, upgrade happens only on explicit new-feature mutation/import, not at startup. Avoid downgrading an installation after new-feature data is saved.

Tests cover task navigation/completion/undo/visibility/sorting; marinade scaling and named portions; raw→cooked→eat accounting/partial leftovers/retries/reversals; partial nutrition and scaling; safe recipe/plan revision; photos/inventory/purchases preserved; legacy decoding and persistence. Private database may be mounted read-only for local checks, never CI. Public CI uses synthetic fixtures.
