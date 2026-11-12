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
    /// The change count right after our last write: while the pasteboard still has it, it holds our Code.
    private var copiedChangeCount: Int?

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
        copiedChangeCount = copied
        schedule(delay()) { [pasteboard] in
            Self.clear(pasteboard, ifStillAt: copied)
        }
    }

    /// Clears the clipboard straight away if it still holds the last Code copied, e.g. when the app quits
    /// before the delay has elapsed. Never wipes content the user copied since.
    public func clearNowIfStillOurs() {
        guard let copiedChangeCount else { return }
        Self.clear(pasteboard, ifStillAt: copiedChangeCount)
    }

    private static func clear(_ pasteboard: any ClearablePasteboard, ifStillAt copied: Int) {
        if pasteboard.changeCount == copied {
            pasteboard.clear()
        }
    }
}
