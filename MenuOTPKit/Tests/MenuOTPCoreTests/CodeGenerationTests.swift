import Foundation
import Testing
import MenuOTPCore

/// RFC 6238 Appendix B. The reference code uses a different seed length per algorithm.
private let seeds: [Algorithm: String] = [
    .sha1: "12345678901234567890",
    .sha256: "12345678901234567890123456789012",
    .sha512: "1234567890123456789012345678901234567890123456789012345678901234",
]

private func account(_ algorithm: Algorithm, digits: Int, period: Int = 30) -> Account {
    Account(
        issuer: "Example",
        label: "alice@example.com",
        secret: Secret(bytes: Data(seeds[algorithm]!.utf8)),
        algorithm: algorithm,
        digits: digits,
        period: period,
        addedAt: Date(timeIntervalSince1970: 0)
    )
}

private func at(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

@Suite("Code generation")
struct CodeGenerationTests {
    @Test(arguments: [
        (59.0, Algorithm.sha1, "94287082"),
        (59, .sha256, "46119246"),
        (59, .sha512, "90693936"),
        (1111111109, .sha1, "07081804"),
        (1111111109, .sha256, "68084774"),
        (1111111109, .sha512, "25091201"),
        (1111111111, .sha1, "14050471"),
        (1111111111, .sha256, "67062674"),
        (1111111111, .sha512, "99943326"),
        (1234567890, .sha1, "89005924"),
        (1234567890, .sha256, "91819424"),
        (1234567890, .sha512, "93441116"),
        (2000000000, .sha1, "69279037"),
        (2000000000, .sha256, "90698825"),
        (2000000000, .sha512, "38618901"),
        (20000000000, .sha1, "65353130"),
        (20000000000, .sha256, "77737706"),
        (20000000000, .sha512, "47863826"),
    ])
    func matchesRFC6238Vectors(time: TimeInterval, algorithm: Algorithm, expected: String) {
        #expect(account(algorithm, digits: 8).code(at: at(time)).value == expected)
    }

    @Test func truncatesToSixDigitsKeepingLeadingZeros() {
        #expect(account(.sha1, digits: 6).code(at: at(1234567890)).value == "005924")
        #expect(account(.sha256, digits: 6).code(at: at(59)).value == "119246")
        #expect(account(.sha512, digits: 6).code(at: at(1111111111)).value == "943326")
    }

    @Test func groupsCodeForDisplay() {
        #expect(account(.sha1, digits: 6).code(at: at(1234567890)).grouped == "005 924")
        #expect(account(.sha1, digits: 8).code(at: at(1234567890)).grouped == "8900 5924")
    }

    @Test(arguments: [
        (59.0, 30, 1),
        (59, 60, 1),
        (1111111109, 30, 1),
        (1111111109, 60, 31),
        (1234567890, 30, 30),
        (1234567890.5, 30, 30),
        (1234567891, 30, 29),
        (1234567891, 60, 29),
    ])
    func reportsSecondsRemainingInPeriod(time: TimeInterval, period: Int, expected: Int) {
        #expect(account(.sha1, digits: 6, period: period).code(at: at(time)).secondsRemaining == expected)
    }

    @Test func codeIsExpiringSoonOnlyInTheLastFiveSeconds() {
        let a = account(.sha1, digits: 6)
        #expect(a.code(at: at(1234567914)).isExpiringSoon == false) // 6 s left
        #expect(a.code(at: at(1234567915)).isExpiringSoon == true) // 5 s left
        #expect(a.code(at: at(1234567919)).isExpiringSoon == true) // 1 s left
        #expect(a.code(at: at(1234567920)).isExpiringSoon == false) // new Period, 30 s left
    }

    @Test func sixtySecondPeriodKeepsTheSameCodeAcrossThirtySeconds() {
        let a = account(.sha1, digits: 6, period: 60)
        #expect(a.code(at: at(1200)).value == a.code(at: at(1259)).value)
        #expect(a.code(at: at(1259)).value != a.code(at: at(1260)).value)
    }

    /// Defensive: Import skips such Accounts, but a damaged Vault must not crash the popover.
    @Test(arguments: [(0, 30), (-1, 30), (12, 30), (6, 0), (6, -30)])
    func unsupportedDigitsOrPeriodStillProduceACodeWithoutTrapping(digits: Int, period: Int) {
        let code = account(.sha1, digits: digits, period: period).code(at: at(1234567890))

        #expect(!code.value.isEmpty)
        #expect(code.value.allSatisfy { $0.isNumber })
        #expect(code.secondsRemaining >= 1)
    }
}

@Suite("Period countdown")
struct PeriodCountdownTests {
    @Test func sharedRingCountsDownWithoutAnAccount() {
        #expect(Period.secondsRemaining(period: 30, at: at(1234567890)) == 30)
        #expect(Period.secondsRemaining(period: 30, at: at(1234567891)) == 29)
        #expect(Period.secondsRemaining(period: 30, at: at(59)) == 1)
        #expect(Period.secondsRemaining(period: 60, at: at(1111111109)) == 31)
    }
}
