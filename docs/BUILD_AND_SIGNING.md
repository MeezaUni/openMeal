# Build, signing and artifact boundaries

openMeal targets iOS 18 or later and iPhone, including iPhone 16 Pro. It is a native Swift 6 SwiftUI app using SwiftData, Charts, Foundation, PhotosUI, UserNotifications and an optional HealthKit adapter. No third-party runtime library or internet service is required. The Foundation package is shared by the app and domain tests.

## Reproducible project

Open `openMeal.xcodeproj` on a Mac with Xcode 26.2. Shared scheme: `openMeal`. The committed Xcode project is generated deterministically from the local Swift file inventory:

```sh
python3 scripts/generate_project.py
```

This uses Python's standard library; XcodeGen/CocoaPods are not required. Regenerate after adding/removing Swift files and review the project diff. The project references `OpenMealCore` from the local Swift package at the repository root. The normal app target has no signing entitlement file and never constructs HKHealthStore while HealthKit is disabled. Default bundle identifier `app.openmeal.personal` must be changed for your own explicit Apple App ID before device signing.

On macOS:

```sh
swift test
xcodebuild test -project openMeal.xcodeproj -scheme openMeal \
  -destination 'platform=iOS Simulator,id=YOUR_SIMULATOR_UDID' \
  -parallel-testing-enabled NO -resultBundlePath artifacts/openMeal.xcresult \
  CODE_SIGNING_ALLOWED=NO
```

Use `xcrun simctl list devices available` to choose an actual installed simulator. The CI workflow selects the installed Xcode 26.2 and creates an iPhone simulator against an available iOS runtime dynamically. It fails if the expected Xcode or an iOS runtime is absent. It installs jsonschema 4.26.0 into a temporary validation virtual environment; this is a development-only dependency.

## Three separate workflows

`.github/workflows/ios.yml` runs on branch pushes, pull requests and manual dispatch. It verifies project generation, validates examples, runs Foundation tests and invokes the native scheme's SwiftData integration and UI tests. Failures propagate. The artifact `simulator-tests-and-screenshots` includes an xcresult bundle, test log and simulator screenshot where available. Test attachments retain UI screenshots. A simulator artifact cannot be installed on an iPhone.

`.github/workflows/unsigned-device.yml` is manual only. It archives a device executable without signing or HealthKit and wraps Payload into `openMeal-UNSIGNED-NONINSTALLABLE.ipa`. The artifact name explicitly says it is not installable. External re-signing is a separate process; an unsigned/ad-hoc signature cannot establish HealthKit authorization. This path is analogous to the inspected Erhu workflow's unsigned device packaging, not proof of valid device installation.

`.github/workflows/signed-device.yml` is manual only and uses the protected `ios-signing` environment. Configure environment protection/reviewers in GitHub before placing credentials there. It checks profile expiry, exact explicit App ID/team and (when requested) HealthKit entitlement before archive. It verifies the code signature and exports an IPA with the selected export method. Provisioning must match export method and include the destination UDID for development/ad-hoc builds. App Store Connect exports follow Apple's upload/distribution flow rather than arbitrary direct installation.

Required GitHub environment secrets:

- `IOS_CERTIFICATE_P12_BASE64`: base64 of an Apple signing certificate plus private key.
- `IOS_CERTIFICATE_PASSWORD`: P12 password.
- `IOS_PROFILE_BASE64`: base64 of the matching provisioning profile.
- `IOS_TEAM_ID`: Apple development team identifier.
- `IOS_BUNDLE_ID`: explicit registered bundle identifier.

Use a Development certificate/profile for development export or an appropriate Distribution certificate/profile for ad-hoc/App Store Connect. The workflow derives `CODE_SIGN_IDENTITY` from the profile's get-task-allow entitlement. Certificates and profiles are written only to the ephemeral runner temp directory/keychain and removed in an always-run cleanup step. Only the exported product is uploaded. Do not put credentials, profiles, private backups or real photos in this repository.

## HealthKit capability

Normal builds omit HealthKit entitlement and `OPENMEAL_HEALTHKIT`; the settings screen explains this and presents no authorization/sync button. `HKHealthStore` is constructed only after the capability-enabled compile-time guard and `HKHealthStore.isHealthDataAvailable()` succeed.

For a signed HealthKit build, register an explicit App ID with HealthKit enabled, create a fresh profile with `com.apple.developer.healthkit = true`, and select `healthkit=true` on the signed workflow. This adds `openMeal/Resources/HealthKit.entitlements` and the compilation condition. A custom/external re-sign must preserve and authorize the same capability; adding an entitlement text file without a matching profile is insufficient. Never enable the compilation condition alone.

The adapter requests only body mass, dietary energy, protein, carbohydrate, fat and water. Sync occurs only from the explicit settings action after Health is enabled and authorized. It writes known values with deterministic sync identifiers and revisions, omits unknown nutrients, and deletes corrected/removed owned samples by exact sync ID scoped to HKSource.default. Persisted metadata is committed only after HealthKit succeeds. HealthKit does not disclose read denial and permission status does not prove every record is readable. An explicit read action displays the latest readable Health body-weight sample without inserting a local measurement. Other imported Health metric summaries are not surfaced. End-to-end HealthKit behavior, correction retries and external re-sign compatibility require physical-device validation.

## What has actually run

On Windows, Swift 6.2.4 Linux Docker can run Foundation tests and parse native Swift syntax. It cannot typecheck Apple frameworks, compile an iOS executable, render the app, execute SwiftData/UI tests, sign an IPA or verify installation. No successful Xcode build, CI run, simulator launch, IPA installation or iPhone/HealthKit test is established by these local checks. CI workflows and Apple tests are provided but unrun until an authorized push and macOS execution. See VALIDATION_REPORT.md for actual executed counts.

GitHub Actions macOS usage may consume paid minutes depending on account/repository allowance. Manual device workflows run only when dispatched; simulator validation cancels superseded runs on the same ref and times out after 40 minutes. Do not equate an uploaded artifact with a tested release.

### First native CI diagnostic

Run 46290146223 passed its macOS domain and schema checks, then the native app attempted both arm64 and x86_64 simulator compilation while its local Swift package had only arm64. The x86_64 import failed with `Unable to find module dependency: OpenMealCore`. Debug now explicitly uses `ONLY_ACTIVE_ARCH=YES` to match the selected simulator/package architecture; Release keeps full standard architectures. This fix requires a new native run. Compilation now happens before expensive simulator boot; UI tests use the resulting build without rebuilding.
