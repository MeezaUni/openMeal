# Known limitations and release gates

## Required before personal-use readiness

- Xcode26.2 successfully builds and launches the default app in an iPhone16Pro simulator. The last completed run passes all12 native persistence/input tests and all5 UI flows, including cooking/partial eating/raw stock; the expanded19-test run passes all13 integration and5/6 UI cases. The shopping-toggle interaction fix awaits a rerun. The optional HealthKit path compiles; its physical behavior remains unverified.
- Actual light/dark screenshots have been inspected and large-text navigation passes. Full workflow coverage, VoiceOver, Reduce Motion and device behavior remain acceptance gates.
- An unsigned arm64/iPhoneOS archive and IPA were produced successfully by run46302646271, including a separate successful optional-HealthKit compile. No installable signed IPA, provisioning compatibility, iPhone installation or real-device behavior is claimed.
- HealthKit behavior and entitlements require a correctly provisioned physical-device test. The default build deliberately runs without capability access. Local tracking is independent of HealthKit.
- The reviewed branch has been published under explicit user authorization; routine CI fixes are authorized. No signing secrets, deployment or release publication were authorized.

## Implemented source with remaining scope/verification gaps

- The Health adapter writes/corrects openMeal-owned nutrition/water/body-mass records; a guarded latest-body-weight read is also available; activity/steps/workout/height dashboards and waist HealthKit synchronization are not implemented. Request descriptions/types must match the enabled feature set. Entitlement-denied paths remain unverified on device.
- Generic custom unit names beyond the documented unit enum are unsupported; arbitrary density/count conversions are never guessed. Ingredient conversion overrides, richer substitution metadata and some recipe storage/safety fields can be imported, but not every metadata field has a dedicated native editor yet.
- Named prepared containers now support portion or measured-weight separation, balanced transfers and individual consumption/storage. Their domain conservation/retry/undo tests pass; the new native container sheet still awaits simulator verification.
- Lots support waste and storage status. Spoilage is now explicitly classified and reversible. Per-ingredient reserve, package-size, preferred-store and package-price preferences now drive reviewed suggestions; the new native editor compiles; its preview flow is being rerun after correcting the test toggle target. Shopping now reviews the active plan's next7 days, lets users adjust package quantities, groups by category/store and shares text. Standalone pantry/catalogue/recipe exports round-trip successfully; core controls compile on Apple; complete Files/purchase UI acceptance remains.
- Initial storage is a single atomic SwiftData aggregate. This is intentional for transaction reliability in a personal dataset; larger datasets need measured performance work. No large-dataset scrolling/image/cache benchmark has run.
- Initial format1 has no released legacy database to migrate. Unsupported versions reject safely; a concrete older-version migration is not claimed.
- Photo backups use a native `.openmealbackup` directory package, not ZIP. Only this documented bounded layout is supported. JSON-only restore cannot recover photos that are not present. iOS Files/share behavior requires simulator/device validation.
- Pending reminders are bounded/rolled forward during app activity. iOS cannot guarantee exact delivery or unlimited background execution. Timer/notification deep links, permission denial, background transitions and all accessibility settings require device/runtime verification.
- Bundled ingredient photography is not redistributed. Clean native category icons and local user photos are the offline fallback. No network imagery or unlicensed openGym assets are used.
- The supplied exam/pantry/weekly-plan examples are explicit opt-in demonstrations. Nutrients without identifiable labels/sources remain unknown, so these fixtures cannot promise complete calorie/macro totals or dietary outcomes.

See PROGRESS.md and VALIDATION_REPORT.md for exact current evidence. A green domain suite is not a declaration that all 13 product phases are complete.

An original app icon asset catalogue is included, but App Store-upload readiness is not claimed. Manual barcode entry works; barcode scanning is not implemented. Corrupt startup stores are retained, but a dedicated in-app recovery/restore screen at startup is not yet provided. Settings now provides image browsing and explicit unused-photo cleanup; historical/undo references and shared filenames are protected by tested reference indexing. Untracked files left after a filesystem deletion failure may remain until app-data removal.
