import Foundation

/// Reads entitlements straight out of a compiled app, using only Foundation so the
/// same file can be compiled into the command-line check that CI runs.
///
/// iOS has no public call that returns an app's own entitlements, so this walks the
/// Mach-O header to the embedded code signature.
enum SignatureReader {
    static let healthKitKey = "com.apple.developer.healthkit"

    struct Entitlements {
        /// Keys from the XML entitlements blob.
        var xmlKeys: Set<String> = []
        /// Whether the DER blob, which iOS 15 and later enforces, names HealthKit.
        var derHasHealthKit = false

        var hasHealthKit: Bool { xmlKeys.contains(SignatureReader.healthKitKey) && derHasHealthKit }
    }

    struct Profile {
        var hasHealthKit: Bool
        var expires: Date?
    }

    enum Failure: LocalizedError {
        case notMachO, noSignature, malformed

        var errorDescription: String? {
            switch self {
            case .notMachO: "The app file is not in a format this test understands."
            case .noSignature: "The app file has no code signature."
            case .malformed: "The code signature could not be read."
            }
        }
    }

    // MARK: Code signature

    static func entitlements(inExecutable data: Data) throws -> Entitlements {
        let bytes = [UInt8](data)
        guard little32(bytes, 0) == 0xfeed_facf else { throw Failure.notMachO }
        guard let commandCount = little32(bytes, 16) else { throw Failure.malformed }

        var cursor = 32
        for _ in 0..<commandCount {
            guard let command = little32(bytes, cursor),
                  let size = little32(bytes, cursor + 4), size >= 8 else { throw Failure.malformed }
            if command == 0x1d { // LC_CODE_SIGNATURE
                guard let start = little32(bytes, cursor + 8) else { throw Failure.malformed }
                return try entitlements(inSuperBlobAt: start, of: bytes)
            }
            cursor += size
        }
        throw Failure.noSignature
    }

    private static func entitlements(inSuperBlobAt start: Int, of bytes: [UInt8]) throws -> Entitlements {
        guard big32(bytes, start) == 0xfade_0cc0,
              let count = big32(bytes, start + 8) else { throw Failure.malformed }

        var result = Entitlements()
        for index in 0..<count {
            guard let offset = big32(bytes, start + 12 + index * 8 + 4),
                  let magic = big32(bytes, start + offset),
                  let length = big32(bytes, start + offset + 4),
                  length >= 8, start + offset + length <= bytes.count else { throw Failure.malformed }
            let body = Data(bytes[(start + offset + 8)..<(start + offset + length)])

            if magic == 0xfade_7171 {
                result.xmlKeys = Set(plist(body)?.keys.map { $0 } ?? [])
            } else if magic == 0xfade_7172 {
                result.derHasHealthKit = derNamesHealthKit(body)
            }
        }
        return result
    }

    /// Looks for the exact key as a DER UTF8String (tag 0x0c, then its length), so
    /// "…healthkit.access" on its own does not count.
    private static func derNamesHealthKit(_ body: Data) -> Bool {
        let key = Array(healthKitKey.utf8)
        return body.range(of: Data([0x0c, UInt8(key.count)] + key)) != nil
    }

    // MARK: Simulator

    /// Simulator builds keep entitlements in a `__TEXT,__entitlements` section instead.
    static func simulatorEntitlements(inExecutable data: Data) throws -> Entitlements {
        let bytes = [UInt8](data)
        guard little32(bytes, 0) == 0xfeed_facf else { throw Failure.notMachO }
        guard let commandCount = little32(bytes, 16) else { throw Failure.malformed }

        var cursor = 32
        for _ in 0..<commandCount {
            guard let command = little32(bytes, cursor),
                  let size = little32(bytes, cursor + 4), size >= 8 else { throw Failure.malformed }
            if command == 0x19, let sections = little32(bytes, cursor + 64) { // LC_SEGMENT_64
                for index in 0..<sections {
                    let section = cursor + 72 + index * 80
                    guard section + 80 <= bytes.count else { throw Failure.malformed }
                    let name = String(decoding: bytes[section..<(section + 16)].prefix { $0 != 0 }, as: UTF8.self)
                    guard name == "__entitlements",
                          let length = little32(bytes, section + 40),
                          let offset = little32(bytes, section + 48),
                          offset + length <= bytes.count else { continue }
                    let keys = plist(Data(bytes[offset..<(offset + length)]))?.keys.map { $0 } ?? []
                    return Entitlements(xmlKeys: Set(keys), derHasHealthKit: keys.contains(healthKitKey))
                }
            }
            cursor += size
        }
        return Entitlements()
    }

    // MARK: Provisioning profile

    /// The profile is a signed envelope with a plain XML plist inside it.
    static func profile(_ data: Data) -> Profile? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let root = plist(Data(data[start.lowerBound..<end.upperBound])) else { return nil }
        let granted = root["Entitlements"] as? [String: Any] ?? [:]
        return Profile(hasHealthKit: granted[healthKitKey] as? Bool == true,
                       expires: root["ExpirationDate"] as? Date)
    }

    // MARK: Helpers

    private static func plist(_ data: Data) -> [String: Any]? {
        try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }

    private static func little32(_ bytes: [UInt8], _ at: Int) -> Int? {
        guard at >= 0, at + 4 <= bytes.count else { return nil }
        return (0..<4).reduce(0) { $0 | Int(bytes[at + $1]) << (8 * $1) }
    }

    private static func big32(_ bytes: [UInt8], _ at: Int) -> Int? {
        guard at >= 0, at + 4 <= bytes.count else { return nil }
        return (0..<4).reduce(0) { $0 << 8 | Int(bytes[at + $1]) }
    }
}
