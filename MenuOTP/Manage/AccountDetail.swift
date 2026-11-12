import MenuOTPCore
import SwiftUI

/// The selected Account's details. Read-only for now; editing and deletion arrive in ticket 04.
struct AccountDetail: View {
    let account: Account

    var body: some View {
        Form {
            Section {
                LabeledContent("Display Name", value: account.displayName ?? "—")
                LabeledContent("Issuer", value: account.issuer ?? "—")
                LabeledContent("Label", value: account.label ?? "—")
                LabeledContent("Link", value: account.link?.absoluteString ?? "—")
            }
            Section {
                // The Secret is never shown in clear text.
                LabeledContent("Secret", value: "•••••••••••• (not editable)")
                LabeledContent("Parameters", value: "\(account.algorithm.displayName) · \(account.digits) digits · \(account.period)s")
                LabeledContent("Added", value: account.addedAt.formatted(date: .abbreviated, time: .shortened))
            }
        }
        .formStyle(.grouped)
    }
}
