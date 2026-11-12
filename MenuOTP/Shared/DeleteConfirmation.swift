import MenuOTPCore

/// The wording both delete confirmations use: the Manage window's Delete and the popover's Remove.
enum DeleteConfirmation {
    static let warning = "You will lose access to its Codes unless you have another copy."

    static func title(_ verb: String, _ account: Account) -> String {
        "\(verb) “\(account.mainLine)”?"
    }
}
