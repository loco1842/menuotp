import SwiftUI

/// The Manage window's Add menu. Ticket 01 has Enter manually; Paste URI, Scan from screen
/// and Import from files… are added by tickets 02, 07 and 05.
struct AddMenu: View {
    @Binding var sheet: ManageSheet?

    var body: some View {
        Menu {
            Button("Enter manually") {
                sheet = .accountForm(AccountFormRequest())
            }
        } label: {
            Label("Add", systemImage: "plus")
        }
        .help("Add an Account")
    }
}
