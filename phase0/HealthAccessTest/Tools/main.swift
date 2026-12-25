import Foundation

// Usage: check-signature <executable>
// Prints whether the same reader the app uses finds HealthKit in a signed executable.
let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let found = try SignatureReader.entitlements(inExecutable: data)
print("xml=\(found.xmlKeys.contains(SignatureReader.healthKitKey)) der=\(found.derHasHealthKit)")
