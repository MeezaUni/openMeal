import SwiftUI
import UserNotifications
import OpenMealCore

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var settings = ApplicationSettings()
    @State private var calories = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var fiber = ""
    @State private var sugar = ""
    @State private var sodium = ""
    @State private var water = ""
    @State private var height = ""
    @State private var age = ""
    @State private var foods = ""
    @State private var dislikes = ""
    @State private var equipment = ""
    @State private var notificationStatus = "Checking…"
    @State private var initialized = false
    @State private var healthStatus = ""
    @State private var healthBusy = false
    @State private var eraseConfirmation = ""
    @State private var eraseData = false
    var body: some View {
        Form {
            Section("Profile") { TextField("Name", text: $settings.displayName); NumericField(title: "Age (optional)", text: $age); NumericField(title: "Height (cm, optional)", text: $height); TextField("Time zone", text: $settings.timeZone).autocorrectionDisabled(); TextField("Currency", text: $settings.currency).textInputAutocapitalization(.characters); TextField("Preferred foods, comma separated", text: $foods); TextField("Dislikes, comma separated", text: $dislikes); TextField("Equipment, comma separated", text: $equipment) }
            Section("Daily targets") { NumericField(title: "Calories (kcal)", text: $calories); NumericField(title: "Protein (g)", text: $protein); NumericField(title: "Carbohydrates (g)", text: $carbs); NumericField(title: "Fat (g)", text: $fat); NumericField(title: "Fiber (g)", text: $fiber); NumericField(title: "Sugar (g)", text: $sugar); NumericField(title: "Sodium (mg)", text: $sodium); NumericField(title: "Water (ml)", text: $water); Text("Targets are optional and manually controlled. No calorie deficit is calculated.").font(.caption).foregroundStyle(.secondary) }
            Section("Appearance & cooking") { Picker("Appearance", selection: $settings.appearance) { Text("System").tag("system"); Text("Light").tag("light"); Text("Dark").tag("dark") }; Toggle("Keep display awake in cooking mode", isOn: $settings.keepScreenAwake) }
            Section("Local reminders") {
                LabeledContent("Permission", value: notificationStatus)
                if let error = NativeNotifications.shared.lastError { Text(error).font(.footnote).foregroundStyle(.secondary) }
                Button("Enable notifications") { Task { do { try await NativeNotifications.shared.requestPermission(); await updatePermission() } catch { store.error = error.localizedDescription } } }
                Button("Open iOS notification settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                ForEach(["meal", "prepare", "marinate", "defrost", "expiry", "water", "shopping", "reconcile", "measurement", "event", "timer"], id: \.self) { category in Toggle(category.capitalized, isOn: Binding(get: { settings.reminderCategories.contains(category) }, set: { enabled in settings.reminderCategories.removeAll { $0 == category }; if enabled { settings.reminderCategories.append(category) } })) }
                Stepper("Lead time: \(settings.reminderLeadMinutes) min", value: $settings.reminderLeadMinutes, in: 0...120, step: 5)
                Stepper("Quiet hours begin: \(settings.quietStartHour):00", value: $settings.quietStartHour, in: 0...23); Stepper("Quiet hours end: \(settings.quietEndHour):00", value: $settings.quietEndHour, in: 0...23)
                Text("Denied permission does not affect meals or timers in the app. Pending reminders are replaced using stable IDs, capped at 60, with timer slots reserved.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Apple Health") {
                if NativeHealth.isCapabilityEnabled {
                    Toggle("Enable Apple Health", isOn: $settings.healthEnabled)
                    if settings.healthEnabled != store.state.settings.healthEnabled { Text("Save this preference, then reopen Settings to use Health actions.").font(.caption).foregroundStyle(.secondary) }
                    Button("Authorize and sync owned records") { healthBusy = true; Task { defer { healthBusy = false }; do { try await NativeHealth.shared.authorize(); healthStatus = try await NativeHealth.shared.sync(store: store) } catch { store.error = error.localizedDescription } } }.disabled(healthBusy || !settings.healthEnabled || !store.state.settings.healthEnabled)
                    Button("Read latest Health weight") { healthBusy = true; Task { defer { healthBusy = false }; do { try await NativeHealth.shared.authorizeWeightRead(); if let weight = try await NativeHealth.shared.latestWeight() { healthStatus = "Latest Health weight: \(weight.kilograms.formatted(.number.precision(.fractionLength(1)))) kg · \(weight.date.formatted(date: .abbreviated, time: .shortened)). This does not create a local measurement." } else { healthStatus = "No readable weight sample was returned. Health may have no data or read permission may be unavailable." } } catch { store.error = error.localizedDescription } } }.disabled(healthBusy || !settings.healthEnabled || !store.state.settings.healthEnabled)
                    if !healthStatus.isEmpty { Text(healthStatus).font(.caption) }
                } else { Text("This build runs without HealthKit. A separately provisioned build with the HealthKit capability is required.").font(.footnote).foregroundStyle(.secondary) }
            }
            Section { NavigationLink("Import, export & backups", destination: DocumentsView()); Text("openMeal · iOS 18+ · Local storage only").font(.caption).foregroundStyle(.secondary) }
            Section("Images & privacy") {
                NavigationLink("Manage local photos", destination: ImageManagementView())
                Text("Records and photographs stay on this device unless you explicitly export or share them. No account, backend or analytics is used. Apple Health sharing is optional.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("About") {
                LabeledContent("App version", value: (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown") + " (" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown") + ")")
                LabeledContent("JSON schema", value: "1")
                Text("Uses Apple system frameworks and SF Symbols. No third-party runtime libraries. App icon is original artwork; photographs are user provided. openGym was a design reference; its code and images are not bundled.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("Data management") {
                NavigationLink("Create a backup before erasing", destination: DocumentsView())
                Button("Erase all app data…", role: .destructive) { eraseData = true }
                Text("Erasing removes local records and photos. Samples already shared with Apple Health remain managed in Health.").font(.caption).foregroundStyle(.secondary)
            }
        }.keyboardDismissal().navigationTitle("Settings").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } } }.operationErrors()
            .task { await updatePermission() }
            .alert("Erase all local openMeal data?", isPresented: $eraseData) {
                TextField("Type ERASE to confirm", text: $eraseConfirmation)
                Button("Cancel", role: .cancel) { eraseConfirmation = "" }
                Button("Erase data", role: .destructive) {
                    guard eraseConfirmation == "ERASE" else { store.error = "No data was erased. Type ERASE exactly to confirm."; return }
                    if store.commit({ $0 = StoreState() }) {
                        do { if FileManager.default.fileExists(atPath: LocalImages.directory.path) { try FileManager.default.removeItem(at: LocalImages.directory) }; ThumbnailCache.cache.removeAllObjects(); dismiss() }
                        catch { store.error = "Database erased, but some photos could not be removed: " + error.localizedDescription }
                    }
                    eraseConfirmation = ""
                }
            } message: { Text("This cannot be undone without a backup. All current records and local photos will be deleted.") }
            .onAppear {
                guard !initialized else { return }; initialized = true; settings = store.state.settings
                calories = Format.input(settings.targets.values.calories); protein = Format.input(settings.targets.values.protein); carbs = Format.input(settings.targets.values.carbohydrates); fat = Format.input(settings.targets.values.fat); water = Format.input(settings.targets.waterML); age = settings.age.map(String.init) ?? ""; height = Format.input(settings.heightCM); foods = settings.preferredFoods.joined(separator: ", "); dislikes = settings.dislikes.joined(separator: ", "); equipment = settings.equipment.joined(separator: ", ")
                fiber = Format.input(settings.targets.values.fiber); sugar = Format.input(settings.targets.values.sugar); sodium = Format.input(settings.targets.values.sodium)
            }
    }
    private func updatePermission() async { let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus; notificationStatus = status == .authorized || status == .provisional ? "Enabled" : status == .denied ? "Denied — open iOS Settings" : "Not requested" }
    private func save() {
        if store.commit({ state in
            guard TimeZone(identifier: settings.timeZone) != nil else { throw DomainError("Enter a valid IANA time zone, such as Asia/Kolkata.") }; guard settings.currency.count == 3 else { throw DomainError("Currency must be a three-letter code.") }
            settings.targets.values = try .init(calories: Format.optional(calories), protein: Format.optional(protein), carbohydrates: Format.optional(carbs), fat: Format.optional(fat), fiber: Format.optional(fiber), sugar: Format.optional(sugar), sodium: Format.optional(sodium))
            settings.targets.waterML = try Format.optional(water)
            if age.isEmpty { settings.age = nil } else { guard let value = Int(age), value > 0 && value < 130 else { throw DomainError("Enter a valid age.") }; settings.age = value }
            settings.heightCM = try Format.optional(height)
            settings.preferredFoods = foods.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }; settings.dislikes = dislikes.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }; settings.equipment = equipment.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            if !NativeHealth.isCapabilityEnabled { settings.healthEnabled = false }; state.settings = settings
        }) { dismiss() }
    }
}
