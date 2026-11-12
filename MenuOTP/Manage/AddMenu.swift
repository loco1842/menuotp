import SwiftUI

/// The Manage window's Add menu: Paste URI and Enter manually; Scan from screen
/// and Import from files… are added by tickets 07 and 05.
struct AddMenu: View {
    @Binding var sheet: ManageSheet?

    var body: some View {
        Menu {
            Button("Paste URI") {
                sheet = .accountForm(AccountFormRequest(pasting: Clipboard.string()))
            }
            Button("Enter manually") {
                sheet = .accountForm(AccountFormRequest())
            }
        } label: {
            Label("Add", systemImage: "plus")
        }
        .help("Add an Account")
    }
}
