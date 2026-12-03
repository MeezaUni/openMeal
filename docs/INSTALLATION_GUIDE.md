# Installation guide

The user reported installing the previous IPA on an iPhone through SideStore. Automated build/test results and remaining device acceptance gates are recorded in VALIDATION_REPORT.md; installation alone does not verify all workflows or HealthKit.

## Updating the existing SideStore installation

Keep an external backup first using Plan → Import & export → Save photo-inclusive backup. Sign `openMeal-friendly.ipa`, version 0.5.0 (6), with the same SideStore account/effective bundle identifier and install as an update. Do not uninstall or reset. The package is unsigned; SideStore must sign it. Build/test evidence and checksum are in VALIDATION_REPORT.md. Physical update on this iPhone remains unverified.

For the December 3 simpler-interface update, no data import is needed. **Log → Change date → Yesterday / Planned date / Choose another date → Save date** corrects late logging. Open a meal to **Start cooking** or **I ate this**. Cooking has **Swap ingredient** for one-session replacements. See USER_GUIDE.md. Keep version 0.4.0 or newer after saving date-only intake; older versions cannot read store/reader3.

## Earlier reconciliation workflows (separate from the December 3 update)

Only use these if separately reconciling or restoring reviewed data. They are unnecessary for date correction or session replacements. Choose one data workflow. For guarded in-place reconciliation: Plan → Import & export → Reconcile exported data → choose the reviewed reconciliation JSON → inspect preview → explicitly confirm. It checks the supplied source snapshot, applies actual preparation/corrections/spoilage atomically and makes identical retries no-ops. Later unrelated changes safely conflict; export/reconcile current data rather than bypassing the conflict.

For a clean snapshot: extract the transport ZIP, then Preview backup restoration and select the enclosed .openmealbackup package. Review counts and explicitly confirm replacement. A reset is unnecessary. The full reconciled package already contains photos and actual ledger history; do not also import the old pantry, component references or reconciliation request. Repeated restore would replace later activity, so never use it as a refresh after logging new actions.

Photo-only recovery uses Save mapped photo archive / Preview photo archive import. A full photo backup can supply just images without restoring old food data. Missing photos in a clean JSON can be attached from a mapped archive/full backup before replacement. IDs reassociate automatically; conflicting identities/bytes reject. Keep images private and retain the original backup.

Actual confirmed preparation remains completed: do not undo it or prepare again. Cooking uses named raw prepared portions; eating is separate. Pending whole-food stock requires a new remaining-weight measurement; uncertain source storage requires explicit confirmation in lot details. See RECONCILIATION_WORKFLOW.md and the private READ-ME-FIRST.html. Do not downgrade after using new fields.

## Mac simulator

1. Install Xcode 26.2 and an iOS simulator runtime.
2. Open `openMeal.xcodeproj`, select the `openMeal` scheme and an available iPhone simulator.
3. Build and run. Run Product > Test for Apple persistence and UI tests; `swift test` runs the Foundation domain tests separately.
4. Inspect actual screenshots and test failures. Simulator success does not verify physical-device HealthKit or installation.

## Your iPhone

1. Use an Apple development team and register a unique explicit bundle identifier. Set the app target's bundle identifier and team in Signing & Capabilities.
2. Connect/pair your iPhone with Xcode, trust the development computer, enable iOS Developer Mode if requested, and select the device.
3. Build/run using the matching development profile. Do not add HealthKit unless your App ID/profile authorizes it.
4. Verify launch, save/relaunch persistence, Photos/Camera, notification permissions, foreground/background timers, Files exports/restores and accessibility on the actual iPhone. Test with synthetic records before entering valuable personal data.
5. For HealthKit, create the capability-enabled signed variant described in BUILD_AND_SIGNING.md and test its opt-in workflow independently.

## GitHub Actions on a Windows development machine

The user has authorized publishing codex/native-foundation and CI fixes. Open Actions > Native validation for each pushed commit. Download `simulator-tests-and-screenshots`; open the xcresult on a Mac, or inspect its exported test summary, attachments and light/dark screenshots. A passing Linux `swift test` alone does not establish a passing native build.

For an unsigned device package, dispatch Manual unsigned device archive. Its IPA is **not installable**. It is only a device executable package intended for a separate signing process; its existence does not establish a valid HealthKit capability.

For signed export, configure the protected `ios-signing` GitHub environment and the five secrets listed in BUILD_AND_SIGNING.md. Dispatch Manual signed device IPA, select the export method matching your profile and optionally enable HealthKit only with a matching capability profile. Download `signed-device-export`. Use Xcode Devices and Simulators, Apple Configurator, or an Apple-supported distribution flow appropriate to your provisioning. Development/ad-hoc provisioning must include the iPhone UDID. App Store Connect export requires its separate upload and distribution process. Certificates/profile expiry, trust and iOS policies affect installation; successful export does not prove installation.

## First launch

The database starts empty. No nutrition targets, groceries, weights or sample inventory are inserted as personal records.

- Today > Settings: choose the time zone, currency, profile preferences and optional manual nutrition/water targets. Save. Time zones use IANA names, for example `Asia/Kolkata`.
- Pantry > Add ingredient: create a definition and enter only nutrition you know, with its source and raw/cooked/as-sold basis. Blank nutrition stays unknown. Add a local photo from Photos or Camera if desired.
- Open the ingredient > Add existing stock for food you already own: enter what remains and keep unknown original quantities, dates and prices blank. Use Record purchase for new purchases; it creates one lot per purchase. Unknown quantities require reconciliation before preparation allocation. Edit lot details later to correct dates/price/notes without changing quantities.
- Plan > Recipes: create ingredients and ordered cooking instructions. Schedule a recipe for a specific date/time, or import an example JSON via Plan > Import & export and review its preview before confirming. Examples are synthetic opt-in files.
- Ingredient > Shopping preferences: optionally configure a reserve, package size, preferred store and package price. Shopping reviews the next seven days and configured staples, showing exact shortages separately from rounded purchase suggestions. Confirm replacement before applying the list. Buy records actual purchased quantity/price and creates one inventory lot/ledger operation.
- Meal > Start cooking: check ingredients, change actual quantities, follow instructions and use timestamp timers. Choose Finish cooking → Save cooked food only when ingredients have actually been used. This creates prepared food and deducts raw stock once.
- Prepared food: log the portion or measured weight eaten separately. Repeat later for leftovers. Waste/given-away food removes stock without recording consumed nutrition.
- Log: record external meals/snacks, water, body weight and waist measurements. External meals do not deduct pantry stock. Swipe food records to undo their accounting operation.
- Pantry lot: reconcile a measured remaining quantity with a reason; inspect ledger history and reverse supported operations. Dependent operations must be reversed first.
- Import & export: choose privacy fields, preview weekly context and save/share JSON for external planning. Photos never appear in ordinary plan JSON.

Dates/times are anchored to each meal's stored IANA zone. A meal also displays the current device-local equivalent. Device travel does not silently move its planned instant. Scheduling time passing never automatically prepares or consumes food. Historical prepared/consumed meals are protected when plans are revised.

## Backups and recovery

Use Import & export > Save photo-inclusive backup for a `.openmealbackup` package containing validated JPEGs and the database manifest. Keep a copy outside the phone. JSON database backups contain photo references and need those existing local files; use the package when moving to another phone.

Preview backup restoration first, inspect record counts, then explicitly confirm replacement. Restore replaces the current database; create a backup first if you need the current data. The package is size/path/image checked before database replacement. New photos use new disk names so a failed restore cannot overwrite current photos. Corrupt or absent images are surfaced; no database reset is performed. Photo files and private exports are never sent to a server by openMeal.

Missing photo files display category/SF Symbol fallbacks. Settings > Manage local photos shows storage and retained images. Unused photos from cancelled forms remain until you explicitly review and confirm cleanup. Current records, archived items, historical/undo snapshots and shared file aliases protect referenced photos. Removing the app may remove its local database/photos; keep external backups. There is no backend recovery service.

If the database cannot open, the app displays a recovery error and retains the database. It does not silently replace it with an empty store. In-app restoration of an already-corrupt SwiftData container is not yet implemented; preserve the device/app data and a prior backup before attempting manual recovery with Xcode/support tools.
