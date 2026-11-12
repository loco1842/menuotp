import SwiftUI

/// Marks an Account whose Secret is identical to another Account's Secret.
struct DuplicateBadge: View {
    var body: some View {
        Text("Duplicate")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.orange.opacity(0.2), in: Capsule())
            .foregroundStyle(.orange)
            .help("Another Account has the same Secret")
    }
}
