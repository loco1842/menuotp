# The popover is an NSStatusItem, not a SwiftUI MenuBarExtra

The menubar popover is hosted by our own `NSStatusItem` and `NSPopover` with the SwiftUI popover view inside, rather than SwiftUI's `MenuBarExtra`. `MenuBarExtra` has no API to open its window from code, and the global hotkey (⌥⌘T) must open the popover. The known workarounds either simulate a click on the status icon, which is reported to stop working on macOS 27, or add the MenuBarExtraAccess package, which would break the rule that `KeyboardShortcuts` is the only third-party dependency.

## Consequences

A small AppKit controller owns the status item and popover and exposes show/close/toggle. The hotkey and the popover's own copy/Esc actions go through it. The popover's look and behaviour still follow prototype variant A.
