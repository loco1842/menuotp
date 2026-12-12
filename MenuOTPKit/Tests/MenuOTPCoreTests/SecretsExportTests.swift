import Foundation
import Testing
@testable import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)
private let friday = Date(timeIntervalSince1970: 1_700_345_600)

/// Zips of the same Export Secrets JSON made by other tools (7-Zip 24 and Info-ZIP's `zip`),
/// password "fixture pass" where encrypted, so Import is checked against zips MenuOTP didn't write.
private enum Fixture {
    static let aesDeflate = Data(base64Encoded: "UEsDBDMAAQBjAABujF0AAAAARAEAAEACAAALAAsAZXhwb3J0Lmpzb24BmQcAAgBBRQMIAHcU5xXI91vQycK1DktBj5PviDsxljxjyyfRbChxurzep4d5xStiXExcQ5W44/7AJ3cvZ42/zvrfILQd7Qicepy0DFOtWzNodWJ/n2yqDGHdb4BzJEJve7EnNbIQZq4SDv5eZhzCijnb2Dp5eSbAy4R8DJMKunrH0p0GmZqA2MpVTQPPwjZCxH7Mr7KCl2s8Q1WHmCnMVBLDvkOPtVSsENm2ht8HpVVSBPHOb9xuIyyxrTE0lddR9FYKNYBTdBc73XEwntUX5C+oUWuvW58/wxUayNg0wmsemQpxFb3le9tPb1cRb3ZUIxPEXQ6nBnXug7c/ovVwsaSVJ5i+fpwHSfQU5zRzeRUCD189mAZHY5x1E32f1Bq78K9PV5pt/ta0OamEB3CBLbrwi0R/E1bLKAvgBUZHYmTL2N+HkPsCOadpGh/Rs1BLAQI/AzMAAQBjAABujF0AAAAARAEAAEACAAALAC8AAAAAAAAAIICkgQAAAABleHBvcnQuanNvbgoAIAAAAAAAAQAYAPzaCQQ3it0BAAAAAAAAAAAAAAAAAAAAAAGZBwACAEFFAwgAUEsFBgAAAAABAAEAaAAAAHgBAAAAAA==")!
    static let aes128Stored = Data(base64Encoded: "UEsDBDMAAQBjAABujF0AAAAAVAIAAEACAAALAAsAZXhwb3J0Lmpzb24BmQcAAgBBRQEAAEp4dJjHmi7znjU8QAfNgDodFQTN5UcbQxvdr/32tbV+WBmHxWCmFTnqPIqrCBppQ5rYDIgc/76DbmQMRKseH3I7hC2Z+U8KIumq2dUjOpEhXAEA/d5/58sYuCFsVbNWzKg2+5gDEmOHRDBkaktJ7L89JqmUs8u5GzNp8vdmJrodNr+2Amhjji0XIrdKAHABSz6hFq7j1OJT8Zq5iRo0BaQZX6X9MA72bDcuRMY35lES/XiqinZj/I6tPLbgqNHD5NEDtSUN2FRpq3972VM2dIhQ5nP4nCECWHNGDwYoSASpempDfc8yGWZuW26HlxX+yrA2Wg7PkQaVcoon+13w/WN0tPWT7uwYxKC6tY9sKtflvnGISPMviL3484xTcmTrFXbvDclgdzg+C3GNfiIV1XNedeF/dHV4rIK8bE5aZCQT/QOetANRZ0/dE1csvPa/8rmbaq/DlWpYO33hwKZunVqxBfmssoJjmZJQHjMraGKzB2puRD7lZjPm8NVDLITloVqk/dsP9qFzquea0ZPcrtdJP3TgTyup7oafQjdtqG8DVbabl5n+z+5y3UbxnuomZ2bGB2uoC1lLz8FARdEsNPn3ONpAnhJeFQNFp48HBuY28F8lpBJiUwYxBz3bD7f5SSvj6POu/x2vlRL9Kv8b+GiU1HvEU0xBu0KPpjuZfa/VfckyjTWGRlRQZNZA9myKf6FcOPtkuH/FdICiBmcg2t7ZCxfyFucANOJSKx4vBvh0EwjZFh8jQAAyr4Tdn3aBrygJgGCmvuOkvpfG9sZj7z4Top3fUEsBAj8DMwABAGMAAG6MXQAAAABUAgAAQAIAAAsALwAAAAAAAAAggKSBAAAAAGV4cG9ydC5qc29uCgAgAAAAAAABABgA/NoJBDeK3QEAAAAAAAAAAAAAAAAAAAAAAZkHAAIAQUUBAABQSwUGAAAAAAEAAQBoAAAAiAIAAAAA")!
    static let plainDeflate = Data(base64Encoded: "UEsDBBQAAAAIAP1tjF2hI+GqJgEAAEACAAALABwAZXhwb3J0Lmpzb25VVAkAA35CHWt+Qh1rdXgLAAEE9QEAAAQAAAAAbZFdS8MwFIbv+ytKL3pladKOioEiE8WiIIUJm4oXWZttYWlS0kSUsf9uk5R2VG8Oh/O8vOfr5Pl+gKtKaK66wEf+R1/w/ZONBtU1qZfKkCABSRZBGMHkFS4QuEYwew+uRiXbC0nVobHaVbGEE6vpnjr77KLWtQz/vOCGGMA1YyPbCVYTaY3WQh4nI9p1egCPVBV6OyGGt4RZghmtyAWg/Ping1At1upg9UOO4lj1aeyMkXW57Uglicqf7lbrt/S+fCjK57TclOG4bW42Dd2CeRa2RFJR5ykI3aj5fEwnMH1TMBZdFzvMvFNgNec+fhp5QL5bIdXsJ4n5CbhBC4AAcD8ZbvjfT/lwcnfbmf9OyAY774Zw3R8kctN1zvar96SCGwH0zt4vUEsBAh4DFAAAAAgA/W2MXaEj4aomAQAAQAIAAAsAGAAAAAAAAQAAAKSBAAAAAGV4cG9ydC5qc29uVVQFAAN+Qh1rdXgLAAEE9QEAAAQAAAAAUEsFBgAAAAABAAEAUQAAAGsBAAAAAA==")!
    static let zipcrypto = Data(base64Encoded: "UEsDBBQACQAIAP1tjF2hI+GqMgEAAEACAAALABwAZXhwb3J0Lmpzb25VVAkAA35CHWt+Qh1rdXgLAAEE9QEAAAQAAAAAysk3oeTMwMgBrtm1XU/RFEjh+28HSh1JfwIsfVcSATAXLXgT9i6/OkdFOPHMMcrpvFIwy5djpslMzu8qz5jC+IUxmN3ivP8vUv1HDDOiAWpgwqyMNoCOTVZ+JsdF21VR4UMPpC3frwxWauRkzlKzTxP7EQ1aCxtvt7t11VChCS3Bf/GoQMh6UGJlX4cN59Qs/2xwqQB97OR6lFVnCYb9+30UacYSjD8F/mtW//YlNmMHXOapfsc5wbktdKW9ZPzMXQScZDRTuSbIilgrltxbfOVnPznAYCqYF2DwhA/IYAkFz70MM3Pg40RKODRf58xi+TuW/mrfPrvnYsIiSMBVT2N0WKP1gmQA3Eeq77kfDu4KsyzxReC2TvEP0fgEvEqQq1L2HYP0okT8bXkWVDuIg628UEsHCKEj4aoyAQAAQAIAAFBLAQIeAxQACQAIAP1tjF2hI+GqMgEAAEACAAALABgAAAAAAAEAAACkgQAAAABleHBvcnQuanNvblVUBQADfkIda3V4CwABBPUBAAAEAAAAAFBLBQYAAAAAAQABAFEAAACHAQAAAAA=")!
    static let json = Data(base64Encoded: "ewogICJhY2NvdW50cyIgOiBbCiAgICB7CiAgICAgICJhZGRlZEF0IiA6ICIyMDI2LTExLTEyVDE0OjA3OjE2WiIsCiAgICAgICJhbGdvcml0aG0iIDogIlNIQTEiLAogICAgICAiZGlnaXRzIiA6IDYsCiAgICAgICJkaXNwbGF5TmFtZSIgOiBudWxsLAogICAgICAiZm9sZGVyIiA6ICJXb3JrIiwKICAgICAgImlzc3VlciIgOiAiR2l0SHViIiwKICAgICAgImxhYmVsIiA6ICJhbGljZSIsCiAgICAgICJsaW5rIiA6IG51bGwsCiAgICAgICJvdHBhdXRoIiA6ICJvdHBhdXRoOi8vdG90cC9HaXRIdWI6YWxpY2U/c2VjcmV0PUpCU1dZM0RQRUhQSzNQWFAmYWxnb3JpdGhtPVNIQTEmZGlnaXRzPTYmcGVyaW9kPTMwJmlzc3Vlcj1HaXRIdWIiLAogICAgICAicGVyaW9kIiA6IDMwLAogICAgICAic2VjcmV0IiA6ICJKQlNXWTNEUEVIUEszUFhQIgogICAgfQogIF0sCiAgImV4cG9ydGVkQXQiIDogIjIwMjYtMTItMTJUMDk6NDA6MDBaIiwKICAiZm9sZGVycyIgOiBbCiAgICB7CiAgICAgICJuYW1lIiA6ICJXb3JrIgogICAgfQogIF0sCiAgImZvcm1hdCIgOiAibWVudW90cC1zZWNyZXRzIiwKICAidmVyc2lvbiIgOiAxCn0K")!
}

@Suite("Export Secrets JSON and zip import")
struct SecretsExportTests {
    private func vaultWithFolders() throws -> Vault {
        var vault = try Vault(store: InMemoryVaultStore())
        let work = try vault.addFolder(named: "Work")
        _ = try vault.add(AccountDraft(issuer: "GitHub", label: "alice", displayName: "Main", link: URL(string: "https://github.com"),
                                       secret: try Secret(base32: "JBSWY3DPEHPK3PXP"), algorithm: .sha256, digits: 8, period: 60,
                                       folderID: work.id), at: monday)
        _ = try vault.add(AccountDraft(issuer: "Loose", secret: try Secret(base32: "GEZDGNBVGY3TQOJQ")), at: monday)
        return vault
    }

    @Test func exportHoldsThePlainSecretTheLinkAndEverythingElse() throws {
        let vault = try vaultWithFolders()
        let data = try SecretsExport.encode(vault.accounts, folders: vault.folders, exportedAt: friday)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(json["format"] as? String == "menuotp-secrets")
        #expect(json["version"] as? Int == 1)
        let accounts = try #require(json["accounts"] as? [[String: Any]])
        #expect(accounts.count == 2)
        let github = accounts[0]
        #expect(github["secret"] as? String == "JBSWY3DPEHPK3PXP")
        #expect(github["otpauth"] as? String == OTPAuthURI.string(for: vault.accounts[0]))
        #expect(github["folder"] as? String == "Work")
        #expect(github["displayName"] as? String == "Main")
        #expect(github["link"] as? String == "https://github.com")
        #expect(github["algorithm"] as? String == "SHA256")
        #expect(github["digits"] as? Int == 8)
        #expect(github["period"] as? Int == 60)
        // Missing values are written as null, not left out.
        #expect(accounts[1].keys.contains("folder"))
        #expect(accounts[1]["folder"] is NSNull)
        #expect(SecretsExport.isExport(data))
        #expect(!SecretsExport.isExport(Data(#"{"accounts":[]}"#.utf8)))
    }

    @Test func importingAnExportRestoresAccountsAndFolders() throws {
        let source = try vaultWithFolders()
        let data = try SecretsExport.encode(source.accounts, folders: source.folders, exportedAt: friday)

        var target = try Vault(store: InMemoryVaultStore())
        let summary = try target.importAccounts(from: [ImportInput(source: "export.json", content: .secretsExport(data))], at: friday)

        #expect(summary.added.count == 2)
        #expect(summary.skipped.isEmpty)
        #expect(target.folders.map(\.name) == ["Work"])
        let github = target.accounts[0]
        #expect(github.folderID == target.folders[0].id)
        #expect(github.displayName == "Main")
        #expect(github.link == URL(string: "https://github.com"))
        #expect(github.secret == source.accounts[0].secret)
        #expect(github.algorithm == .sha256 && github.digits == 8 && github.period == 60)
        #expect(github.addedAt == monday)
        #expect(github.id != source.accounts[0].id)
        #expect(target.accounts[1].folderID == nil)
    }

    @Test func anEntryWithOnlyALinkStillImports() throws {
        let json = #"""
        {"format":"menuotp-secrets","version":1,"accounts":[
          {"otpauth":"otpauth://totp/ACME:bob?secret=JBSWY3DPEHPK3PXP&digits=8&period=60"},
          {"issuer":"Broken","secret":"not base32!"},
          {"issuer":"Seven","secret":"JBSWY3DPEHPK3PXP","digits":7}
        ]}
        """#
        var vault = try Vault(store: InMemoryVaultStore())
        let summary = try vault.importAccounts(from: [ImportInput(source: "hand.json", content: .secretsExport(Data(json.utf8)))], at: friday)

        #expect(summary.added.map(\.issuer) == ["ACME"])
        #expect(summary.added[0].digits == 8 && summary.added[0].period == 60)
        #expect(summary.added[0].addedAt == friday)
        #expect(summary.skipped.map(\.name) == ["Broken", "Seven"])
    }

    @Test func otherJSONAndNewerVersionsAreSkipped() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        let summary = try vault.importAccounts(from: [
            ImportInput(source: "other.json", content: .secretsExport(Data(#"{"hello":1}"#.utf8))),
            ImportInput(source: "future.json", content: .secretsExport(Data(#"{"format":"menuotp-secrets","version":9,"accounts":[]}"#.utf8))),
        ], at: friday)
        #expect(summary.skipped.map(\.reason) == [.malformedSecretsExport, .unsupportedSecretsExportVersion(9)])
    }

    @Test func menuOTPsOwnZipOpensWithItsPassword() throws {
        let zip = try EncryptedZip.archive(fileName: "export.json", contents: Fixture.json, password: "pw 12345", modified: friday)
        let entries = try ZipReader.entries(in: zip)
        #expect(entries.map(\.name) == ["export.json"])
        #expect(entries[0].isEncrypted)
        #expect(try ZipReader.contents(of: entries[0], in: zip, password: "pw 12345") == Fixture.json)
        #expect(throws: ZipReadError.wrongPassword) { try ZipReader.contents(of: entries[0], in: zip, password: "nope") }
        #expect(throws: ZipReadError.passwordRequired) { try ZipReader.contents(of: entries[0], in: zip, password: nil) }
    }

    @Test(arguments: [("7-Zip AES-256 deflate", Fixture.aesDeflate), ("7-Zip AES-128 stored", Fixture.aes128Stored)])
    func aesZipsFromOtherToolsOpen(_ name: String, _ zip: Data) throws {
        let entry = try #require(try ZipReader.entries(in: zip).first)
        #expect(entry.isEncrypted)
        #expect(try ZipReader.contents(of: entry, in: zip, password: "fixture pass") == Fixture.json, "\(name)")
        #expect(throws: ZipReadError.wrongPassword) { try ZipReader.contents(of: entry, in: zip, password: "wrong") }
    }

    @Test func anUnencryptedZipOpensWithoutAPassword() throws {
        let entry = try #require(try ZipReader.entries(in: Fixture.plainDeflate).first)
        #expect(!entry.isEncrypted)
        #expect(try ZipReader.contents(of: entry, in: Fixture.plainDeflate, password: nil) == Fixture.json)
    }

    @Test func zipCryptoAndGarbageAreRefused() throws {
        let entry = try #require(try ZipReader.entries(in: Fixture.zipcrypto).first)
        #expect(throws: ZipReadError.unsupported) { try ZipReader.contents(of: entry, in: Fixture.zipcrypto, password: "fixture pass") }
        #expect(throws: ZipReadError.malformed) { try ZipReader.entries(in: Data("not a zip".utf8)) }
        for length in [0, 10, 100, Fixture.aesDeflate.count - 1] {
            // Truncated zips throw instead of trapping.
            _ = try? ZipReader.entries(in: Fixture.aesDeflate.prefix(length)).first.map {
                try ZipReader.contents(of: $0, in: Fixture.aesDeflate.prefix(length), password: "fixture pass")
            }
        }
    }

    @Test func aDamagedZipWithTheRightPasswordIsReportedAsDamaged() throws {
        var zip = try EncryptedZip.archive(fileName: "export.json", contents: Fixture.json, password: "pw 12345", modified: friday)
        let entry = try #require(try ZipReader.entries(in: zip).first)
        // Flip a byte of the encrypted data: past the 51-byte header, the 16-byte salt and 2-byte verifier.
        zip[51 + 18 + 5] ^= 0xFF
        #expect(throws: ZipReadError.malformed) { try ZipReader.contents(of: entry, in: zip, password: "pw 12345") }
    }

    @Test func anEntryDeclaringMoreThanTheSizeLimitIsRefusedBeforeInflating() throws {
        var zip = Fixture.plainDeflate
        let entry = try #require(try ZipReader.entries(in: zip).first)
        // Declare a 1 GB uncompressed size in the central directory (offset 24 of the header).
        let end = zip.count - 22
        let directory = (0..<4).reduce(0) { $0 | Int(zip[end + 16 + $1]) << (8 * $1) }
        for (index, byte) in [0x00, 0x00, 0x00, 0x40].enumerated() { zip[directory + 24 + index] = UInt8(byte) }
        let large = try #require(try ZipReader.entries(in: zip).first)
        #expect(large.name == entry.name)
        #expect(throws: ZipReadError.unsupported) { try ZipReader.contents(of: large, in: zip, password: nil) }
    }

    @Test func inflatingStopsAtTheDeclaredSize() throws {
        // Declare a smaller uncompressed size than the stream really holds: refused, not over-read.
        var zip = Fixture.plainDeflate
        let end = zip.count - 22
        let directory = (0..<4).reduce(0) { $0 | Int(zip[end + 16 + $1]) << (8 * $1) }
        zip[directory + 24] = 10
        zip[directory + 25] = 0
        zip[directory + 26] = 0
        zip[directory + 27] = 0
        let entry = try #require(try ZipReader.entries(in: zip).first)
        #expect(throws: ZipReadError.malformed) { try ZipReader.contents(of: entry, in: zip, password: nil) }
    }

    @Test func aDeflatedEntryWithNoDataIsMalformedNotATrap() throws {
        // Declare a compressed size of 0 for a deflated entry that claims a nonzero size.
        var zip = Fixture.plainDeflate
        let end = zip.count - 22
        let directory = (0..<4).reduce(0) { $0 | Int(zip[end + 16 + $1]) << (8 * $1) }
        for index in 0..<4 { zip[directory + 20 + index] = 0 }
        let entry = try #require(try ZipReader.entries(in: zip).first)
        #expect(throws: ZipReadError.malformed) { try ZipReader.contents(of: entry, in: zip, password: nil) }
    }

    @Test func crcMatchesTheStandardCheckValue() {
        #expect(CRC32.checksum(Data("123456789".utf8)) == 0xCBF4_3926)
    }
}
