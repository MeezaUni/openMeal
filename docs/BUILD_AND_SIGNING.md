# Build, signing and artifact boundaries

openMeal targets iOS 18 or later and iPhone, including iPhone 16 Pro. It is a native Swift 6 SwiftUI app using SwiftData, Charts, Foundation, PhotosUI, UserNotifications and an optional HealthKit adapter. No third-party runtime library or internet service is required. The Foundation package is shared by the app and domain tests.

## Reproducible project

Open `openMeal.xcodeproj` on a Mac with Xcode 26.2. Shared scheme: `openMeal`. The committed Xcode project is generated deterministically from the local Swift file inventory:

```sh
python3 scripts/generate_project.py
```

This uses Python's standard library; XcodeGen/CocoaPods are not required. Regenerate after adding/removing Swift files and review the project diff. The project references `OpenMealCore` from the local Swift package at the repository root. The normal app target has no signing entitlement file and never constructs HKHealthStore while HealthKit is disabled. Default bundle identifier is `app.openmeal.personal`. Signing must match the selected App ID/profile; when updating an existing installation, retain its effective bundle identifier and signing identity to preserve its app data.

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

`.github/workflows/unsigned-device.yml` is manual only. It archives a device executable without signing or HealthKit and wraps Payload into `openMeal-UNSIGNED-NONINSTALLABLE.ipa`. It also separately compiles the optional HealthKit path without running or packaging that variant. Run [46318282043](https://github.com/MeezaUni/openMeal/actions/runs/46318282043) succeeded for 3350c07. The downloaded IPA is arm64/iPhoneOS, minimum iOS 18.0, version 0.1.0 (1), 1,130,258 bytes. It has no provisioning profile, signature resources or Mach-O LC_CODE_SIGNATURE command. SHA256: `4463a3870a7713eaacf2a637d244ff70e033d1681315f6b7ef9bd18496fcf00d`. Local file: `build/unsigned-3350c07/openMeal-UNSIGNED-NONINSTALLABLE.ipa`. The GitHub artifact is retained for 7 days; rerun the manual workflow afterward. External re-signing is a separate process; an unsigned/ad-hoc signature cannot establish HealthKit authorization. This is device packaging evidence, not proof of installation.

The inventory stock update is version0.1.1(2), source `7fdb2425f2a090f46791fb3aaad3ac4e9c702576`. [Unsigned run46375203643](https://github.com/MeezaUni/openMeal/actions/runs/46375203643) passes archive, separate optional-HealthKit compilation and packaging. The inspected IPA is 1,140,830 bytes, arm64/iPhoneOS, minimum iOS18, same bundle ID, with no provisioning profile/signature resources/LC_CODE_SIGNATURE. SHA256: `586e99eb1bad2c41dc7651a7458ea4da3e9965505bed1c236977c925ba5cee59`. Local copy: `C:/Users/MAK/Desktop/openMeal-stock-fix.ipa`. The user reported the previous IPA installed using SideStore. Sign/install this as an update with the same identity; no uninstall, reset or reimport is needed. Current simulator evidence is recorded separately in VALIDATION_REPORT.md.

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

The sync action requests write permission for body mass, dietary energy, protein, carbohydrate, fat and water. The separate latest-weight action requests only body-mass read permission. Both require the saved enabled preference; a pending disabled toggle also disables the actions. Sync writes known values with deterministic identifiers and revisions, omits unknown nutrients, and deletes corrected/removed owned samples by exact sync ID scoped to HKSource.default. Persisted metadata is committed only after HealthKit succeeds. HealthKit does not disclose read denial and permission status does not prove every record is readable. The latest-weight read displays a readable sample without inserting a local measurement. Other imported Health metric summaries are not surfaced. End-to-end HealthKit behavior, correction retries and external re-sign compatibility require physical-device validation.

## What has actually run

Current0.4.0(5) application source668a185 matches native-tested31aa130. [Native](https://github.com/MeezaUni/openMeal/actions/runs/47095052543) passes169 core plus43 selected native tests (39 integration+4 UI),0 failures/skips. [Archive](https://github.com/MeezaUni/openMeal/actions/runs/47094916627) passes Release, optional-HealthKit compilation and packaging. Final unsigned IPA:1,481,604bytes,SHA256 `1edaecc3ac3728d1a5f4aa93e76897fb68fe2e009567087c9a99cd64de0cef2b`. Full-run/focused-rerun scope is documented in VALIDATION_REPORT.md. Install with the existing SideStore identity without resetting or importing data. Physical update/HealthKit remain unverified.

### Historical0.3.0 evidence


Version0.3.0(4) at `3bbb05720a1ae0fe37b626cdfd38564dc19b5859` passes162 core tests,43 native tests (32 integration+11UI),16 public JSON documents/nine schemas and deterministic105-object project checks. [Native](https://github.com/MeezaUni/openMeal/actions/runs/46564110192) uses macOS15.8.2 ARM/Xcode26.2/iOS26.2. [Archive](https://github.com/MeezaUni/openMeal/actions/runs/46564114654) passes Release archive, optional-HealthKit compilation and unsigned packaging. App/core/project match b82e731; subsequent changes are tests/contracts/docs.

Final openMeal-reconciled.ipa:1,433,562bytes,SHA256 `456cfc1e3da2492243a866ef7bb2a137ce3c605fb4e7eb4533ddd3807c242d6f`,same app.openmeal.personal,arm64/iPhoneOS,iOS18minimum,no profile/signature/private exports. SideStore must sign using the existing identity for an in-place update. No physical update or HealthKit verification is claimed. Older archive evidence elsewhere in this document is historical. See VALIDATION_REPORT.md/INSTALLATION_GUIDE.md for evidence and explicit data-workflow choices.

GitHub Actions macOS usage may consume paid minutes depending on account/repository allowance. Manual device workflows run only when dispatched; simulator validation cancels superseded runs on the same ref and times out after 40 minutes. Do not equate an uploaded artifact with a tested release.

### First native CI diagnostic

Run 46290146223 passed its macOS domain and schema checks, then the native app attempted both arm64 and x86_64 simulator compilation while its local Swift package had only arm64. The x86_64 import failed with `Unable to find module dependency: OpenMealCore`. Debug now explicitly uses `ONLY_ACTIVE_ARCH=YES` to match the selected simulator/package architecture; Release keeps full standard architectures. Subsequent native runs verify this fix. Compilation now happens before expensive simulator boot; UI tests use the resulting build without rebuilding.

Manual native/unsigned dispatch offers standard ARM runners macos-26 (default) or macos-15. Both use the same explicitly checked /Applications/Xcode_26.2.app and unchanged test/archive commands. Select macos-15 when the macos-26 pool is queued; runner inventories may change, so the Xcode-path check remains mandatory. Reference: https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md . No paid larger-runner label is used.
