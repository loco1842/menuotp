import Foundation

/// A minimal protobuf wire-format reader: just enough to walk a message's fields.
///
/// Every read is bounds-checked and throws ``ProtobufReader/Malformed`` rather than trapping,
/// because the bytes come from outside (a QR code).
struct ProtobufReader {
    struct Malformed: Error {}

    /// One field of a message: its number and value.
    enum Field {
        case varint(number: UInt64, value: UInt64)
        case bytes(number: UInt64, value: [UInt8])
        /// A 64- or 32-bit fixed field; nothing MenuOTP reads uses them, so the value is dropped.
        case fixed(number: UInt64)

        var number: UInt64 {
            switch self {
            case .varint(let number, _), .bytes(let number, _), .fixed(let number): number
            }
        }
    }

    private let bytes: [UInt8]
    private var position = 0

    init(_ bytes: [UInt8]) {
        self.bytes = bytes
    }

    /// Reads every field of the message, in order.
    static func fields(of bytes: [UInt8]) throws(Malformed) -> [Field] {
        var reader = ProtobufReader(bytes)
        var fields: [Field] = []
        while let field = try reader.nextField() {
            fields.append(field)
        }
        return fields
    }

    /// The next field, or nil at the end of the message.
    mutating func nextField() throws(Malformed) -> Field? {
        guard position < bytes.count else { return nil }
        let key = try readVarint()
        let number = key >> 3
        guard number > 0 else { throw Malformed() }
        switch key & 0x7 {
        case 0:
            return .varint(number: number, value: try readVarint())
        case 1:
            try skip(8)
            return .fixed(number: number)
        case 2:
            let length = try readVarint()
            guard length <= UInt64(bytes.count - position) else { throw Malformed() }
            let start = position
            position += Int(length)
            return .bytes(number: number, value: Array(bytes[start..<position]))
        case 5:
            try skip(4)
            return .fixed(number: number)
        default:
            // Groups (3, 4) are long deprecated; 6 and 7 aren't wire types.
            throw Malformed()
        }
    }

    /// A base-128 varint of up to 10 bytes (negative int32s are sign-extended to 10 bytes).
    private mutating func readVarint() throws(Malformed) -> UInt64 {
        var value: UInt64 = 0
        for index in 0..<10 {
            guard position < bytes.count else { throw Malformed() }
            let byte = bytes[position]
            position += 1
            value |= UInt64(byte & 0x7F) << UInt64(7 * index)
            if byte & 0x80 == 0 { return value }
        }
        throw Malformed()
    }

    private mutating func skip(_ count: Int) throws(Malformed) {
        guard count <= bytes.count - position else { throw Malformed() }
        position += count
    }
}
