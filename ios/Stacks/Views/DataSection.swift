import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Settings › Data: iCloud sync status, bank CSV import and CSV export.
struct DataSection: View {
    @Query private var expenses: [Expense]
    @State private var picking = false
    @State private var imported: CSVImport.Result?
    @State private var importError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row(StacksStore.iCloudAvailable ? "icloud.fill" : "icloud.slash",
                StacksStore.iCloudAvailable ? "Syncing with iCloud" : "iCloud sync is off",
                StacksStore.iCloudAvailable ? "Your devices on this Apple Account stay in step. Data goes to your iCloud, never to us."
                    : "Sign in to iCloud in the Settings app to sync your iPhone and iPad.")
            Button { picking = true } label: {
                row("square.and.arrow.down", "Import from your bank (CSV)",
                    "Download your transactions as CSV from your bank's website or app, then pick the file.")
            }
            .buttonStyle(.plain)
            if let importError {
                Text(importError).font(Look.font(12, weight: .medium)).foregroundStyle(Look.bad)
            }
            if let url = CSVExport.file(for: expenses) {
                ShareLink(item: url) {
                    row("square.and.arrow.up", "Export CSV", "\(expenses.count) entries")
                }
                .buttonStyle(.plain)
            }
        }
        #if DEBUG
        // Screenshot and test runs: STACKS_IMPORT=/path/to/file.csv opens the import preview straight away.
        .onAppear {
            if let path = ProcessInfo.processInfo.environment["STACKS_IMPORT"] { load(.success(URL(fileURLWithPath: path))) }
        }
        #endif
        .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText, .text]) { result in
            load(result)
        }
        .sheet(isPresented: Binding(get: { imported != nil }, set: { if !$0 { imported = nil } })) {
            if let imported {
                CSVImportView(result: imported).presentationBackground { StyleBackground() }.styled()
            }
        }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Look.heading).iconSlot(24)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Look.font(13)).foregroundStyle(Look.ink)
                Text(detail).font(Look.font(11, weight: .medium)).foregroundStyle(Look.dim)
            }
            Spacer(minLength: 0)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private func load(_ result: Result<URL, Error>) {
        importError = nil
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            importError = "Couldn't read that file."
            return
        }
        do {
            imported = try CSVImport.parse(text)
        } catch let failure as CSVImport.Failure {
            importError = switch failure {
            case .empty: "That file has no rows."
            case .noDateColumn: "Couldn't find a date column. Check the file has a header row with \"Date\"."
            case .noAmountColumn: "Couldn't find an amount column (Amount, or Debit and Credit)."
            }
        } catch {
            importError = "Couldn't read that file."
        }
    }
}
