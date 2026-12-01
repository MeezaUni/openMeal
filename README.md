# openMeal

An independent offline iPhone app for pantry stock, dated meal plans, cooking, prepared batches, nutrition logs and weekly planning with an external assistant. SwiftUI + SwiftData, iOS 18 or later. No account, server, embedded AI, subscription, advertisements or analytics.

**Development status:** version0.3.0(4) adds guarded actual-data reconciliation, private mapped photo export/merge and useful generic nutrition estimates. All162 core and43 native tests pass; Release archive/packaging pass. Current evidence and checksums are in [the validation report](docs/VALIDATION_REPORT.md). [Reconciliation workflow](docs/RECONCILIATION_WORKFLOW.md) explains safe in-place/clean snapshot alternatives. The existing preparation → cooking → separate eating ledger remains intact. Physical iPhone update and HealthKit require separate verification.

## Daily flow

Add ingredients and purchases → import or manually create a dated plan → preview shortages → shop → confirm actual preparation → log the amount eaten separately → keep leftovers as prepared stock. Share compact weekly context with ChatGPT, discuss your next week, and import its documented JSON. Every core workflow is designed to work manually and offline.

The five tabs are Today, Plan, Log, Pantry and Stats. Recipes, batches, shopping and Settings are reached from those tabs. Empty production data stays empty until you explicitly add or import content. Example data is opt-in demonstration content, not dietary advice or seeded personal inventory.

## Development

Open `openMeal.xcodeproj` on a Mac with Xcode 26.2 (CI selects that version). Domain logic is the local `OpenMealCore` Swift package, containing no Apple UI/persistence dependencies. Run `swift test` to exercise it. On this Windows machine:

```powershell
docker run --rm --mount "type=bind,source=C:\Users\MAK\Desktop\openGym-main\openMeal,target=/workspace" --workdir /workspace swift:6.2.4-noble swift test
python scripts/validate_examples.py
```

The image used during development is `swift:6.2.4-noble`, digest `sha256:576698469fd3cf95b2abdeb91a7571d3afcd91806c87283dd01d564803554c0f`. Docker is only a development compiler, not an application backend. Native UI and SwiftData tests run on macOS through GitHub Actions after an authorized push. Do not install a simulator app on an iPhone. An unsigned IPA must be signed with a suitable provisioning profile before installation; HealthKit requires compatible capability entitlements.

## Documentation

- [Project summary](docs/PROJECT_SUMMARY.md), [architecture](docs/ARCHITECTURE.md), [data model](docs/DATA_MODEL.md), [design system](docs/DESIGN_SYSTEM.md), [decisions](docs/DECISIONS.md).
- [JSON contract](docs/JSON_SCHEMA.md), [ChatGPT handoff](docs/CHATGPT_HANDOFF.md), machine-readable [schemas](schemas/) and opt-in [examples](examples/).
- [User guide](docs/USER_GUIDE.md), [build/signing](docs/BUILD_AND_SIGNING.md), [installation](docs/INSTALLATION_GUIDE.md).
- [Security](docs/SECURITY.md), [testing strategy](docs/TESTING_STRATEGY.md), [validation evidence](docs/VALIDATION_REPORT.md), [known limitations](docs/KNOWN_LIMITATIONS.md).

openGym was inspected as a visual/interaction reference; its AGPL-3.0 source and separately licensed imagery are not copied. The implementation and Git repository are separate.
