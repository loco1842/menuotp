import MenuOTPCore
import SwiftUI

/// The outcome of one Import, shown in the import summary sheet after every Import.
struct ImportReport: Identifiable {
    let id = UUID()
    var summary: ImportSummary?
    /// Set when the imported Accounts couldn't be saved; nothing was added then.
    var failure: String?
}

/// The import summary: how many Accounts were added, what was skipped and why,
/// and how many of the added Accounts are Duplicates.
struct ImportSummarySheet: View {
    let report: ImportReport
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Import Summary").font(.title2.weight(.semibold))

            if let failure = report.failure {
                Label(failure, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }

            if let summary = report.summary {
                VStack(alignment: .leading, spacing: 6) {
                    Label(addedText(summary.added.count), systemImage: "checkmark.circle")
                    if summary.duplicateCount > 0 {
                        Label(duplicatesText(summary.duplicateCount), systemImage: "square.on.square")
                            .foregroundStyle(.orange)
                    }
                    Label(skippedText(summary.skipped.count), systemImage: "minus.circle")
                        .foregroundStyle(summary.skipped.isEmpty ? .secondary : .primary)
                }

                if !summary.skipped.isEmpty {
                    List(Array(summary.skipped.enumerated()), id: \.offset) { _, entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.entry.map { "\(entry.source) — \($0)" } ?? entry.source)
                                .fontWeight(.medium)
                            Text(entry.reason.errorDescription ?? "Skipped.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(minHeight: 120, maxHeight: 260)
                }

                if summary.duplicateCount > 0 {
                    Text("Duplicates share a Secret with another Account. Review them in the sidebar before deleting anything.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func addedText(_ count: Int) -> String {
        count == 1 ? "1 Account added" : "\(count) Accounts added"
    }

    private func duplicatesText(_ count: Int) -> String {
        count == 1 ? "1 of the added Accounts is a Duplicate" : "\(count) of the added Accounts are Duplicates"
    }

    private func skippedText(_ count: Int) -> String {
        count == 1 ? "1 entry skipped" : "\(count) entries skipped"
    }
}
