import SwiftUI
import UniformTypeIdentifiers
import OpenMealCore

struct DocumentsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State private var restoring = false
    @State private var exporting = false
    @State private var input: Data?
    @State private var preview: ImportPreview?
    @State private var importedEnvelope: DocumentEnvelope?
    @State private var restoreState: StoreState?
    @State private var photoRestore: PhotoBackup.Validated?
    @State private var confirmRestore = false
    @State private var importingPhotos = false
    @State private var choosingRestorePhotos = false
    @State private var restoreRequiresPhotos = false
    @State private var photoSource: MappedPhotos.Validated?
    @State private var photoPreview: PhotoArchivePreview?
    @State private var document = ExportDocument(data: Data())
    @State private var exportType = UTType.json
    @State private var filename = "openMeal"
    @State private var from = Date.now.addingTimeInterval(-6 * 86400)
    @State private var through = Date.now
    @State private var includeWeight = false
    @State private var includeWaist = false
    @State private var includeExpenses = false
    @State private var includeActivity = false
    @State private var includeProfile = false
    @State private var includeNotes = false
    @State private var exportPreview: String?
    @State private var shareURL: URL?
    @State private var showShare = false
    var body: some View {
        Form {
            Section("Plan import") { NavigationLink("Reconcile exported data") { ReconciliationImportView() }; Button("Choose JSON plan or catalogue", systemImage: "square.and.arrow.down") { input = nil; preview = nil; importedEnvelope = nil; importing = true }; Text("Import is previewed and validated before a single atomic save.").font(.caption).foregroundStyle(.secondary) }
            if let preview {
                Section("Import preview") {
                    LabeledContent("Document", value: preview.documentID); LabeledContent("Revision", value: "\(preview.revision)")
                    Text("Plans +\(preview.addedPlans), updated \(preview.updatedPlans) · Recipes +\(preview.addedRecipes), updated \(preview.updatedRecipes) · Ingredients +\(preview.addedIngredients), updated \(preview.updatedIngredients)")
                    Text("\(preview.mealChanges) meal changes · \(preview.scheduleChanges) schedule changes")
                    if preview.isDuplicate { Text("Already imported. Confirmation changes nothing.") }
                    ForEach(preview.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.footnote) }
                    ForEach(preview.errors, id: \.self) { Text($0).foregroundStyle(.red) }
                    ForEach(preview.historicalImpact, id: \.self) { Text($0).font(.footnote) }
                    ForEach(preview.shortages) { need in Text("Shortage: \(need.name), \(Format.number(need.shortage)) \(need.unit.rawValue)") }
                    if let importedEnvelope { ImportDetails(envelope: importedEnvelope, nutrition: preview.mealNutrition) }
                    Button("Confirm import") { if let input, store.commit({ state in _ = try PlanImporter.apply(data: input, state: &state) }) { self.input = nil; self.preview = nil; importedEnvelope = nil } }.disabled(!preview.errors.isEmpty)
                    Button("Discard preview", role: .cancel) { self.input = nil; self.preview = nil; importedEnvelope = nil }
                }
            }
            Section("Portable data exports") {
                Button("Save ingredient catalogue") { savePortable("openMeal-ingredients") { try DocumentExporter.ingredientCatalogue(state: store.state) } }
                Button("Save current pantry") { savePortable("openMeal-pantry") { try DocumentExporter.pantry(state: store.state) } }
                Button("Save recipes") { savePortable("openMeal-recipes") { try DocumentExporter.recipes(state: store.state) } }
                Text("These JSON files include definitions and notes, without local photos. Pantry export contains current lot balances; use a backup to preserve accounting history.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Weekly context") {
                DatePicker("From", selection: $from, displayedComponents: .date); DatePicker("Through", selection: $through, displayedComponents: .date)
                Toggle("Body weight", isOn: $includeWeight); Toggle("Waist", isOn: $includeWaist); Toggle("Purchase prices", isOn: $includeExpenses); Toggle("Schedule & activity", isOn: $includeActivity); Toggle("Profile", isOn: $includeProfile); Toggle("Private notes", isOn: $includeNotes)
                Button("Preview context JSON") { do { let data = try contextData(); exportPreview = String(decoding: data, as: UTF8.self) } catch { store.error = error.localizedDescription } }
                Button("Save context to Files", systemImage: "square.and.arrow.up") { exportContext(share: false) }
                Button("Share context", systemImage: "square.and.arrow.up") { exportContext(share: true) }
            }
            Section("Private photo archive") {
                Button("Save mapped photo archive", systemImage: "photo.on.rectangle.angled") {
                    do { document=ExportDocument(wrapper:try MappedPhotos.create(state:store.state)); exportType = .openMealPhotos; filename="openMeal-photos-\(Format.date(.now))"; exporting=true }
                    catch { store.error=error.localizedDescription }
                }.accessibilityIdentifier("save-photo-archive")
                Button("Preview photo archive import") { photoSource=nil;photoPreview=nil;importingPhotos=true }.accessibilityIdentifier("preview-photo-archive")
                Text("Photo files and original ingredient/recipe mappings only. A full photo backup can also supply photos without importing its old pantry or history.").font(.caption).foregroundStyle(.secondary)
                if let photoPreview {
                    Text("\(photoPreview.addedImages) added photos · \(photoPreview.ingredientAssignments) ingredient mappings · \(photoPreview.recipeAssignments) recipe mappings")
                    if photoPreview.isDuplicate { Text("Photo mappings are already present; missing local files can still be restored.") }
                    ForEach(photoPreview.warnings,id: \.self) { Text($0).font(.caption) }
                    Button("Import photos and mappings") {
                        do { if let photoSource { try MappedPhotos.merge(photoSource,store:store) };photoSource=nil;self.photoPreview=nil }
                        catch { store.error=error.localizedDescription }
                    }.accessibilityIdentifier("confirm-photo-archive")
                    Button("Cancel photo import",role:.cancel) { photoSource=nil;self.photoPreview=nil }
                }
            }
            Section("Backup & restoration") {
                Button("Save photo-inclusive backup") { do { document = ExportDocument(wrapper: try PhotoBackup.create(state: store.state)); exportType = .openMealBackup; filename = "openMeal-\(Format.date(.now))"; exporting = true } catch { store.error = error.localizedDescription } }
                Button("Save JSON database backup") { do { document = ExportDocument(data: try DocumentExporter.backup(state: store.state)); exportType = .json; filename = "openMeal-database-\(Format.date(.now))"; exporting = true } catch { store.error = error.localizedDescription } }
                Text("JSON backups contain photo references. Use the photo-inclusive package to restore photos on another device.").font(.caption).foregroundStyle(.secondary)
                Button("Preview backup restoration", systemImage: "arrow.counterclockwise") { restoreState=nil;photoRestore=nil;restoreRequiresPhotos=false;restoring = true }
                if let state = restoreState ?? photoRestore?.state {
                    Text("Replace current data with \(state.ingredients.count) ingredients, \(state.recipes.count) recipes, \(state.meals.count) meals, \(state.consumptions.count) consumption records, and \(state.images.count) photos.")
                    if restoreRequiresPhotos {
                        Text("This JSON references photos missing from this installation. Choose your saved photo archive or photo-inclusive backup before restoring.").font(.caption)
                    }
                    if restoreState != nil { Button("Attach photo archive to this snapshot") { choosingRestorePhotos=true } }
                    Button("Restore and replace current database", role: .destructive) { confirmRestore = true }.disabled(restoreRequiresPhotos)
                    Button("Cancel restoration", role: .cancel) { restoreState = nil; photoRestore = nil;restoreRequiresPhotos=false }
                }
            }
        }.environment(\.timeZone, TimeZone(identifier: store.state.settings.timeZone) ?? .current).navigationTitle("Import & export").toolbar { Button("Done") { dismiss() } }.operationErrors()
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                read(result) { url in try previewImport(boundedRead(url)) }
            }
            .fileImporter(isPresented: $restoring, allowedContentTypes: [.json, .openMealBackup]) { result in
                read(result) { url in
                    let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]); guard values.isSymbolicLink != true else { throw DomainError("Symbolic links are not backups.") }
                    if values.isDirectory == true { photoRestore = try PhotoBackup.validate(url: url); restoreState = nil;restoreRequiresPhotos=false }
                    else {
                        let replacement = try DocumentExporter.restore(data: boundedRead(url))
                        restoreRequiresPhotos = replacement.images.contains { asset in
                            guard let url=try? LocalImages.url(asset),let bytes=try? Data(contentsOf:url),bytes.count == asset.byteCount,(try? LocalImages.validated(bytes)) != nil else { return true };return false
                        }
                        restoreState = replacement; photoRestore = nil
                    }
                }
            }
            .fileImporter(isPresented: $importingPhotos, allowedContentTypes: [.openMealPhotos,.openMealBackup,.folder]) { result in
                read(result) { url in
                    let source=try MappedPhotos.validate(url:url)
                    let candidate=try PhotoArchive.preview(manifest:source.manifest,state:store.state)
                    photoSource=source;photoPreview=candidate
                }
            }
            .fileImporter(isPresented: $choosingRestorePhotos, allowedContentTypes: [.openMealPhotos,.openMealBackup,.folder]) { result in
                read(result) { url in
                    guard let restoreState else { throw DomainError("Choose the clean database snapshot first") }
                    let source=try MappedPhotos.validate(url:url)
                    photoRestore=try MappedPhotos.combine(replacement:restoreState,source:source);restoreRequiresPhotos=false
                }
            }
            .fileExporter(isPresented: $exporting, document: document, contentType: exportType, defaultFilename: filename) { result in if case .failure(let error) = result { store.error = error.localizedDescription } }
            .confirmationDialog("Replace all current openMeal data?", isPresented: $confirmRestore, titleVisibility: .visible) { Button("Replace with validated backup", role: .destructive) { do { if let photoRestore { try PhotoBackup.restore(photoRestore, store: store) } else if let restoreState { try store.restore(restoreState) }; self.photoRestore = nil; self.restoreState = nil;restoreRequiresPhotos=false } catch { store.error = error.localizedDescription } }; Button("Cancel", role: .cancel) {} } message: { Text("Create a backup first if you need to preserve the current database. Restoration replaces rather than merges.") }
            .sheet(isPresented: Binding(get: { exportPreview != nil }, set: { if !$0 { exportPreview = nil } })) { NavigationStack { ScrollView { Text(exportPreview ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled).padding() }.navigationTitle("Context preview").toolbar { Button("Done") { exportPreview = nil } } } }
            .sheet(isPresented: $showShare, onDismiss: { if let shareURL { try? FileManager.default.removeItem(at: shareURL) }; shareURL = nil }) { if let shareURL { ShareSheet(urls: [shareURL]) } }
            .onAppear {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--ui-testing"), input == nil, let fixture = ProcessInfo.processInfo.environment["OPENMEAL_UI_TEST_PREVIEW"] {
                    do { try previewImport(Data(fixture.utf8)) } catch { store.error = error.localizedDescription }
                }
                #endif
            }
    }
    private func previewImport(_ data: Data) throws {
        let candidate = try PlanImporter.preview(data: data, state: store.state)
        let envelope = try CoreJSON.decoder().decode(DocumentEnvelope.self, from: data)
        input = data; preview = candidate; importedEnvelope = envelope
    }
    private func boundedRead(_ url: URL) throws -> Data { let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0; guard size <= 25_000_000 else { throw DomainError("JSON file exceeds 25 MB.") }; let data = try Data(contentsOf: url); guard data.count <= 25_000_000 else { throw DomainError("JSON file exceeds 25 MB.") }; return data }
    private func read(_ result: Result<URL, Error>, action: (URL) throws -> Void) { do { let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }; try action(url) } catch { store.error = error.localizedDescription } }
    private func contextData() throws -> Data { try DocumentExporter.weeklyContext(state: store.state, from: Format.date(from, zone: store.state.settings.timeZone), through: Format.date(through, zone: store.state.settings.timeZone), privacy: .init(includeWeight: includeWeight, includeWaist: includeWaist, includeExpenses: includeExpenses, includeActivity: includeActivity, includeProfile: includeProfile, includeNotes: includeNotes)) }
    private func exportContext(share: Bool) {
        do { let data = try contextData(); if share { let url = FileManager.default.temporaryDirectory.appendingPathComponent("openMeal-context-\(UUID().uuidString).json"); try data.write(to: url, options: .atomic); shareURL = url; showShare = true } else { document = ExportDocument(data: data); exportType = .json; filename = "openMeal-weekly-context"; exporting = true } } catch { store.error = error.localizedDescription }
    }
    private func savePortable(_ name: String, data: () throws -> Data) {
        do { document = ExportDocument(data: try data()); exportType = .json; filename = name; exporting = true }
        catch { store.error = error.localizedDescription }
    }
}

private struct ImportDetails: View {
    let envelope: DocumentEnvelope
    let nutrition: [String: NutritionEstimate]
    var body: some View {
        if let plan = envelope.payload.plan {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.name).font(.headline)
                Text("\(plan.startDate)–\(plan.endDate) · \(plan.timeZone)").font(.caption).foregroundStyle(.secondary)
            }
            if !plan.targets.isEmpty {
                DisclosureGroup("Nutrition targets") {
                    ForEach(Array(plan.targets.enumerated()), id: \.offset) { _, target in
                        Text(target.date ?? "Default daily target").font(.headline)
                        NutritionSummary(nutrition: .init(values: target.values))
                        if let water = target.waterML { LabeledContent("Water", value: "\(Format.number(water)) ml") }
                    }
                }
            }
        }
        if !envelope.payload.meals.isEmpty {
            DisclosureGroup("Meal schedule (\(envelope.payload.meals.count))") {
                ForEach(envelope.payload.meals.sorted { ($0.date, $0.time, $0.id) < ($1.date, $1.time, $1.id) }) { meal in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(meal.name).font(.headline)
                        Text("\(meal.date) \(meal.time) · \(meal.timeZone) · \(Format.number(meal.servings)) servings").font(.caption).foregroundStyle(.secondary)
                        if let estimate = nutrition[meal.id] { DisclosureGroup("Nutrition estimate") { NutritionSummary(nutrition: estimate) } }
                    }
                }
            }
        }
        if !envelope.payload.ingredients.isEmpty {
            DisclosureGroup("Ingredient definitions (\(envelope.payload.ingredients.count))") {
                ForEach(envelope.payload.ingredients) { ingredient in
                    VStack(alignment: .leading, spacing: 4) { Text(ingredient.name); Text("Per \(Format.number(ingredient.referenceQuantity)) \(ingredient.referenceUnit.rawValue) · \(ingredient.basis.rawValue)").font(.caption).foregroundStyle(.secondary); if let source = ingredient.source { Text(source).font(.caption) } }
                }
            }
        }
        if !envelope.payload.lots.isEmpty {
            DisclosureGroup("Pantry lots (\(envelope.payload.lots.count))") {
                ForEach(envelope.payload.lots) { lot in
                    let name = envelope.payload.ingredients.first { $0.id == lot.ingredientID }?.name ?? lot.ingredientID
                    VStack(alignment: .leading, spacing: 4) { Text(name); Text("\(Format.lotQuantity(lot)) · \(lot.confidence.rawValue) · \(lot.storage)").font(.caption).foregroundStyle(.secondary) }
                }
            }
        }
    }
}
