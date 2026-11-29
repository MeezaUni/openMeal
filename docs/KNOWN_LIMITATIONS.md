# Known limitations and release gates

## Required before personal-use readiness

- Native code has not yet been type-checked/built with Xcode. Swift syntax parsing and Linux core tests cannot prove SwiftUI, SwiftData, Photos, Charts or HealthKit API compatibility.
- macOS simulator launch, persistence tests, UI flows, actual screenshots and accessibility checks have not run. These are required gates, not completed phases.
- No signed or unsigned device build has been generated yet, and no installable IPA, provisioning compatibility, iPhone installation or real-device behavior is claimed.
- HealthKit behavior and entitlements require a correctly provisioned physical-device test. The default build deliberately runs without capability access. Local tracking is independent of HealthKit.
- GitHub Actions cannot validate the local source until it is committed/pushed to the initially empty remote. The user's specification requires explicit push authorization. No commit or push has occurred.

## Implemented source with remaining scope/verification gaps

- The Health adapter writes/corrects openMeal-owned nutrition/water/body-mass records; a guarded latest-body-weight read is also available; activity/steps/workout/height dashboards and waist HealthKit synchronization are not implemented. Request descriptions/types must match the enabled feature set. Entitlement-denied paths remain unverified on device.
- Generic custom unit names beyond the documented unit enum are unsupported; arbitrary density/count conversions are never guessed. Ingredient conversion overrides, richer substitution metadata and some recipe storage/safety fields can be imported, but not every metadata field has a dedicated native editor yet.
- Prepared food supports equal/fractional portions and measured unequal intake from one recorded yield. A separate named-container/individually weighed portion catalogue is not implemented; multiple containers can currently be represented as separate batches. This remains a product gap relative to the full specification.
- Lots support waste and storage status. Dedicated spoilage/low-stock preferences, staple/package-size preference editors, rich grouping by store and a standalone whole-pantry export shortcut still need a feature-by-feature native pass. Do not present these as finished merely because underlying fields exist.
- Initial storage is a single atomic SwiftData aggregate. This is intentional for transaction reliability in a personal dataset; larger datasets need measured performance work. No large-dataset scrolling/image/cache benchmark has run.
- Initial format1 has no released legacy database to migrate. Unsupported versions reject safely; a concrete older-version migration is not claimed.
- Photo backups use a native `.openmealbackup` directory package, not ZIP. Only this documented bounded layout is supported. JSON-only restore cannot recover photos that are not present. iOS Files/share behavior requires simulator/device validation.
- Pending reminders are bounded/rolled forward during app activity. iOS cannot guarantee exact delivery or unlimited background execution. Timer/notification deep links, permission denial, background transitions and all accessibility settings require device/runtime verification.
- Bundled ingredient photography is not redistributed. Clean native category icons and local user photos are the offline fallback. No network imagery or unlicensed openGym assets are used.
- The supplied exam/pantry/weekly-plan examples are explicit opt-in demonstrations. Nutrients without identifiable labels/sources remain unknown, so these fixtures cannot promise complete calorie/macro totals or dietary outcomes.

See PROGRESS.md and VALIDATION_REPORT.md for exact current evidence. A green domain suite is not a declaration that all 13 product phases are complete.

The initial app has no AppIcon asset catalogue and is not claimed App Store-upload-ready. Manual barcode entry works; barcode scanning is not implemented. Corrupt startup stores are retained, but a dedicated in-app recovery/restore screen at startup is not yet provided.
