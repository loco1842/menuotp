/// The system clipboard as `ClipboardClearer` sees it. `changeCount` must move on every write or clear
/// (by anyone), as `NSPasteboard.changeCount` does.
@MainActor
public protocol ClearablePasteboard: AnyObject {
    var changeCount: Int { get }
    func write(_ string: String)
    func clear()
}

/// Copies Codes and clears them again after a delay, but only if the clipboard still holds the Code
/// MenuOTP copied, judged by the pasteboard change count. Never wipes content the user copied since.
@MainActor
public final class ClipboardClearer {
    public typealias Schedule = @MainActor (_ after: Duration, _ action: @escaping @MainActor () -> Void) -> Void

    private let pasteboard: any ClearablePasteboard
    private let delay: @MainActor () -> Duration
    private let schedule: Schedule

    /// - Parameters:
    ///   - delay: read at each copy, so a changed setting applies to the next copy.
    ///   - schedule: runs `action` once `after` has elapsed (a real timer in the app, manual in tests).
    public init(pasteboard: any ClearablePasteboard, delay: @escaping @MainActor () -> Duration, schedule: @escaping Schedule) {
        self.pasteboard = pasteboard
        self.delay = delay
        self.schedule = schedule
    }

    public func copy(_ string: String) {
        pasteboard.write(string)
        // Snapshot after the write: this is the count the clipboard has while it still holds our Code.
        let copied = pasteboard.changeCount
        schedule(delay()) { [pasteboard] in
            if pasteboard.changeCount == copied {
                pasteboard.clear()
            }
        }
    }
}
