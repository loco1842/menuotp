import MenuOTPCore
import SwiftUI

/// One popover row: main line and second line on the left, the Code on the right.
/// Clicking copies the Code. The Link button shows on hover or selection.
struct AccountRow: View {
    let account: Account
    let code: Code
    let isSelected: Bool
    /// True for a moment after this row's Code was copied by a click.
    var isCopied = false
    let onCopy: () -> Void
    var onOpenLink: () -> Void = {}
    var onEdit: () -> Void = {}
    var onRemove: () -> Void = {}

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(account.mainLine)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                if let second = account.secondLine {
                    Text(second)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let link = account.link {
                    // Just the site, so the row stays one glance wide; the full Link opens from the icon.
                    Text(link.host() ?? link.absoluteString)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 6)
            if isCopied {
                Label("Copied", systemImage: "checkmark")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)
                    .transition(.opacity)
            }
            if let link = account.link, isHovering || isSelected {
                LinkButton(url: link, onOpen: onOpenLink)
            }
            if account.period != PopoverHeader.sharedPeriod {
                CountdownRing(secondsRemaining: code.secondsRemaining, period: account.period, size: 14)
            }
            CodeText(code: code, size: 18)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(background, in: RoundedRectangle(cornerRadius: 6))
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onTapGesture(perform: onCopy)
        .contextMenu {
            Button("Edit…", action: onEdit)
            Divider()
            Button("Remove…", role: .destructive, action: onRemove)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Copies the Code")
    }

    private var background: Color {
        if isSelected { return Color.accentColor.opacity(0.18) }
        if isHovering { return Color.primary.opacity(0.05) }
        return .clear
    }
}
