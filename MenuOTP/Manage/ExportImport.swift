import AppKit
import MenuOTPCore

/// Import from files… with Export Secrets files: a `.json` is read as is; a `.zip` is opened (asking
/// for its password when encrypted, re-asking after a wrong one) and its JSON file read.
@MainActor
enum ExportImport {
    static func isJSON(_ url: URL) -> Bool { url.pathExtension.lowercased() == SecretsExport.fileExtension }
    static func isZip(_ url: URL) -> Bool { url.pathExtension.lowercased() == "zip" }

    /// One Import input per file: its JSON, or why it was skipped.
    static func inputs(for urls: [URL]) async -> [ImportInput] {
        var inputs: [ImportInput] = []
        for url in urls {
            let source = url.lastPathComponent
            guard let data = try? Data(contentsOf: url) else {
                inputs.append(ImportInput(source: source, failure: isZip(url) ? .unreadableZip : .malformedSecretsExport))
                continue
            }
            if isZip(url) {
                switch await openZip(source, data: data) {
                case .success(let json): inputs.append(ImportInput(source: source, content: .secretsExport(json)))
                case .failure(let reason): inputs.append(ImportInput(source: source, failure: reason))
                }
            } else {
                inputs.append(ImportInput(source: source, content: .secretsExport(data)))
            }
        }
        return inputs
    }

    /// The zip's Export Secrets JSON (the first `.json` file that is one).
    private static func openZip(_ source: String, data: Data) async -> Result<Data, ImportSkipReason> {
        let entries: [ZipReader.Entry]
        do { entries = try ZipReader.entries(in: data) } catch { return .failure(.unreadableZip) }
        let candidates = entries.filter {
            $0.name.lowercased().hasSuffix(".\(SecretsExport.fileExtension)") && !$0.name.hasPrefix("__MACOSX/")
        }
        guard !candidates.isEmpty else { return .failure(.noExportInZip) }

        var password: String?
        var message = "Enter the password this export was saved with."
        // Set when an entry couldn't be read; reported only if no later entry is an export.
        var unreadable = false
        for entry in candidates {
            while true {
                if entry.isEncrypted, password == nil {
                    guard let entered = askPassword(source, message: message) else { return .failure(.zipPasswordNotEntered) }
                    password = entered
                }
                let attempt = password
                let result = await Task.detached { () -> Result<Data, ZipReadError> in
                    do { return .success(try ZipReader.contents(of: entry, in: data, password: attempt)) } catch {
                        return .failure(error as? ZipReadError ?? .malformed)
                    }
                }.value
                switch result {
                case .success(let json):
                    if SecretsExport.isExport(json) { return .success(json) }
                case .failure(.wrongPassword), .failure(.passwordRequired):
                    password = nil
                    message = "The password is wrong. Try again."
                    continue
                case .failure(.unsupported), .failure(.malformed):
                    // Damaged, or a kind MenuOTP can't read: try the next entry, and if none is an
                    // export, say the zip is unreadable rather than "no export found".
                    unreadable = true
                }
                break   // on to the next candidate
            }
        }
        return .failure(unreadable ? .unreadableZip : .noExportInZip)
    }

    private static func askPassword(_ source: String, message: String) -> String? {
        let alert = NSAlert()
        alert.messageText = "Open “\(source)”"
        alert.informativeText = message
        alert.addButton(withTitle: "Import")
        alert.addButton(withTitle: "Skip")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        return field.stringValue
    }
}
