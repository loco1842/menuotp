import MenuOTPCore
import SwiftUI

/// Popover header: the filter field and the one shared 30s countdown ring.
struct PopoverHeader: View {
    let now: Date
    let filter: FilterField

    var body: some View {
        HStack(spacing: 8) {
            filter
                .frame(maxWidth: .infinity, alignment: .leading)
            CountdownRing(
                secondsRemaining: Period.secondsRemaining(period: Period.shared, at: now),
                period: Period.shared,
                size: 24
            )
        }
        .padding(10)
    }
}
