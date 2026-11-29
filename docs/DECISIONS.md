# Decisions

| Decision | Rationale and consequence |
|---|---|
| iOS18 minimum | Compatible with iPhone16 Pro; SwiftData/Charts/native navigation available. Older iOS unsupported. SDK version and deployment minimum are different. |
| Swift6 with no runtime third-party libraries | Apple framework stack explicitly requested; Foundation core is portable for Linux tests. |
| Atomic SwiftData snapshot + domain structs | One durable commit across ledger, stock, logs and receipts; easier rollback for personal data volumes. Benchmark larger datasets before changing storage layout. |
| Decimal accounting | Avoid accumulated binary floating-point quantity/money errors. Timers use TimeInterval because they measure elapsed seconds, not stock. |
| Six versioned document kinds plus standalone events | Interoperability stays independent of source code; fixtures and schema must match actual parser. |
| No mandatory calorie target | User enters targets; no automatic deficit/exercise calorie additions. Defaults remain unknown/absent. |
| Persistent operation/import receipts | Repeated taps/restarts/imports cannot create duplicate stock deductions or purchase lots. Changed input under same ID conflicts. |
| Batch preparation and consumption separate | Raw ingredients deducted once; partial eating/sharing/waste of prepared food does not consume raw stock again. |
| Plan-zone anchored instants | Device travel never silently moves the meal schedule. DST gap rejected; repeated time chooses earlier occurrence. |
| No copied openGym assets/source | Inspected reference is AGPL-3.0; implementation remains independent. Native icons + user photos stay offline. |
| HealthKit optional and disabled without capability | Erhu's unsigned/ad-hoc IPA workflow is not proof of HealthKit entitlement support. Validate provisioning and device behavior separately. |
| User-authorized publication only | Remote linked by user, initially empty. Local source is prepared on codex/native-foundation; no commit/push until authorized. |

Sources checked: [Apple SwiftData ModelContext](https://developer.apple.com/documentation/swiftdata/modelcontext), [HealthKit capability](https://developer.apple.com/documentation/Xcode/configuring-healthkit-access), [entitlement diagnostics](https://developer.apple.com/documentation/bundleresources/diagnosing-issues-with-entitlements), [GitHub macOS26 runner inventory](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md), [official Swift Linux installation](https://www.swift.org/install/linux/ubuntu/24_04/). Erhu reference inspected via GitHub API: MeezaUni/Erhu-iOS `.github/workflows/ios.yml` and `publish-beta.yml` on without-animated-art. No assumption of compatible device signing is made.
