import Testing
import MenuOTPCore

/// A pasteboard whose change count moves on every write or clear, like NSPasteboard's.
@MainActor
private final class FakePasteboard: ClearablePasteboard {
    private(set) var changeCount = 0
    private(set) var string: String?

    func write(_ string: String) {
        changeCount += 1
        self.string = string
    }

    func clear() {
        changeCount += 1
        string = nil
    }
}

/// Records each requested delay; the test decides when each timer fires.
@MainActor
private final class ManualScheduler {
    private(set) var delays: [Duration] = []
    private var actions: [@MainActor () -> Void] = []

    func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) {
        delays.append(delay)
        actions.append(action)
    }

    func fire(_ index: Int) { actions[index]() }
}

@MainActor
@Suite("Clipboard clearing")
struct ClipboardClearerTests {
    private let pasteboard = FakePasteboard()
    private let scheduler = ManualScheduler()

    private func clearer(delay: Duration = .seconds(30)) -> ClipboardClearer {
        ClipboardClearer(pasteboard: pasteboard, delay: { delay }, schedule: scheduler.schedule)
    }

    @Test func copyWritesTheCodeAndSchedulesAClearAfterTheDelay() {
        let clearer = clearer(delay: .seconds(45))
        clearer.copy("123456")

        #expect(pasteboard.string == "123456")
        #expect(scheduler.delays == [.seconds(45)])
    }

    @Test func clearsWhenTheClipboardStillHoldsTheCopiedCode() {
        let clearer = clearer()
        clearer.copy("123456")
        scheduler.fire(0)

        #expect(pasteboard.string == nil)
    }

    @Test func leavesTheClipboardAloneWhenSomethingElseWasCopied() {
        let clearer = clearer()
        clearer.copy("123456")
        pasteboard.write("my own text")
        scheduler.fire(0)

        #expect(pasteboard.string == "my own text")
    }

    @Test func anEarlierCopysTimerDoesNotClearALaterCode() {
        let clearer = clearer()
        clearer.copy("111111")
        clearer.copy("222222")
        scheduler.fire(0)
        #expect(pasteboard.string == "222222")

        scheduler.fire(1)
        #expect(pasteboard.string == nil)
    }

    @Test func usesTheDelayConfiguredAtCopyTime() {
        final class Setting { var delay = Duration.seconds(30) }
        let setting = Setting()
        let clearer = ClipboardClearer(pasteboard: pasteboard, delay: { setting.delay }, schedule: scheduler.schedule)
        clearer.copy("111111")
        setting.delay = .seconds(10)
        clearer.copy("222222")

        #expect(scheduler.delays == [.seconds(30), .seconds(10)])
    }
    // MARK: - Clearing on Quit

    @Test func clearingNowRemovesTheCodeWhenTheClipboardStillHoldsIt() {
        let clearer = clearer()
        clearer.copy("123456")

        clearer.clearNowIfStillOurs()

        #expect(pasteboard.string == nil)
    }

    @Test func clearingNowLeavesTheClipboardAloneWhenSomethingElseWasCopied() {
        let clearer = clearer()
        clearer.copy("123456")
        pasteboard.write("my own text")

        clearer.clearNowIfStillOurs()

        #expect(pasteboard.string == "my own text")
    }

    @Test func clearingNowDoesNothingWhenNoCodeWasCopied() {
        pasteboard.write("my own text")
        let clearer = clearer()

        clearer.clearNowIfStillOurs()

        #expect(pasteboard.string == "my own text")
    }
}
