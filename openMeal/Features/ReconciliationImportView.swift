import SwiftUI
import UniformTypeIdentifiers
import OpenMealCore

struct ReconciliationImportView: View {
    @Environment(AppStore.self) private var store
    @State private var choosing = false
    @State private var input: Data?
    @State private var preview: ReconciliationPreview?
    @State private var applied = false

    var body: some View {
        Form {
            Section("Reviewed data reconciliation") {
                Text("Keep a photo-inclusive backup outside the app first. This operation applies confirmed corrections and completed preparation to the matching exported snapshot. Later purchases, cooking or other edits cause a safe conflict.")
                    .font(.footnote).foregroundStyle(.secondary)
                Button("Choose reconciliation JSON", systemImage: "square.and.arrow.down") {
                    input=nil; preview=nil; applied=false; choosing=true
                }.accessibilityIdentifier("reconciliationChooseJSON")
            }
            if let preview {
                Section("Reconciliation preview") {
                    LabeledContent("Document", value: preview.id)
                    LabeledContent("Ingredient corrections", value: String(preview.ingredientCorrections))
                    LabeledContent("Lot corrections", value: String(preview.lotCorrections))
                    LabeledContent("Completed marinade batches", value: String(preview.marinadeBatches))
                    LabeledContent("Assigned portions", value: String(preview.assignedPortions))
                    LabeledContent("Other completed tasks", value: String(preview.completedPhysicalTasks))
                    LabeledContent("Waste operations", value: String(preview.wasteOperations))
                    Text("Preparation deducts ingredients once and records raw prepared food. It does not record eating. Waste is separate from consumption.")
                        .font(.footnote).foregroundStyle(.secondary)
                    ForEach(preview.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.footnote) }
                    if preview.isDuplicate { Text("Already applied. Confirmation changes nothing.") }
                    Button("Confirm reconciliation") {
                        guard let input else { return }
                        if store.commit({ state in _ = try DataReconciliation.apply(data: input, state: &state) }) {
                            self.input=nil; self.preview=nil; applied=true
                        }
                    }.accessibilityIdentifier("confirmReconciliation")
                    Button("Discard preview", role: .cancel) { input=nil; self.preview=nil }
                }
            }
            if applied { Section { Label("Reconciliation saved", systemImage: "checkmark.circle").accessibilityIdentifier("reconciliationSaved") } }
        }
        .navigationTitle("Reconcile exported data")
        .operationErrors()
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.json]) { result in
            do {
                let url=try result.get(); let access=url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let attributes=try url.resourceValues(forKeys: [.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
                guard attributes.isRegularFile == true, attributes.isSymbolicLink != true, let size=attributes.fileSize, size <= PlanImporter.maximumDocumentBytes else { throw DomainError("Choose a reconciliation JSON file smaller than 20 MiB.") }
                try load(Data(contentsOf: url))
            } catch { store.error=error.localizedDescription }
        }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-testing"), input == nil,
               let fixture=ProcessInfo.processInfo.environment["OPENMEAL_UI_TEST_RECONCILIATION"] {
                do { try load(Data(fixture.utf8)) } catch { store.error=error.localizedDescription }
            }
            #endif
        }
    }
    private func load(_ data: Data) throws {
        let result=try DataReconciliation.preview(data: data, state: store.state)
        input=data; preview=result; applied=false
    }
}
