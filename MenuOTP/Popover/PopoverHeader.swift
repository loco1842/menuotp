import MenuOTPCore
import SwiftUI

/// Popover header: (filter field arrives in ticket 03) and the one shared 30s countdown ring.
struct PopoverHeader: View {
    static let sharedPeriod = 30
    let now: Date

    var body: some View {
        HStack(spacing: 8) {
            Text("MenuOTP")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            CountdownRing(
                secondsRemaining: Period.secondsRemaining(period: Self.sharedPeriod, at: now),
                period: Self.sharedPeriod,
                size: 24
            )
        }
        .padding(10)
    }
}
