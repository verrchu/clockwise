// Run from the isolated source tree after extracting the final ZIP.
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

func bytes(_ path: String) -> Data {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)), !data.isEmpty else {
        fail("Missing or empty release input at \(path).")
    }
    return data
}

guard CommandLine.arguments.count == 2,
    let info = try? PropertyListSerialization.propertyList(
        from: bytes("Info.plist"), format: nil) as? [String: Any],
    let executable = info["CFBundleExecutable"] as? String,
    let icon = info["CFBundleIconFile"] as? String,
    info["CFBundlePackageType"] as? String == "APPL"
else { fail("Expected an app bundle and a valid Info.plist.") }

let bundle = CommandLine.arguments[1]
let files = FileManager.default
let binary = "Contents/MacOS/\(executable)"
let resources = "Contents/Resources"
let grdb = "\(resources)/GRDB_GRDB.bundle/Contents"
let originals = [
    "Contents/Info.plist": "Info.plist",
    "\(resources)/\(icon)": "Resources/\(icon)",
    "\(resources)/LICENSE.txt": "LICENSE",
    "\(resources)/GRDB-LICENSE.txt": "Resources/GRDB-LICENSE.txt",
    "\(grdb)/Resources/PrivacyInfo.xcprivacy":
        ".build/checkouts/GRDB.swift/GRDB/PrivacyInfo.xcprivacy",
]
var expected = Set(originals.keys).union([
    binary, "Contents/_CodeSignature/CodeResources", "\(grdb)/Info.plist",
])
let markers = [
    "/Users/", "/Volumes/", "/var/folders/", "/tmp/", files.currentDirectoryPath,
]
.map { Data($0.utf8) }
for path in try files.subpathsOfDirectory(atPath: bundle) {
    let fullPath = "\(bundle)/\(path)"
    let type = try files.attributesOfItem(atPath: fullPath)[.type] as? FileAttributeType
    if type == .typeDirectory { continue }
    guard type == .typeRegular, expected.remove(path) != nil else {
        fail("Unexpected content in the app bundle.")
    }
    let data = bytes(fullPath)
    if let original = originals[path], data != bytes(original) {
        fail("Release copy differs from \(original).")
    }
    guard !markers.contains(where: { data.range(of: $0) != nil }) else {
        fail("Found a local path in \(path).")
    }
}
guard expected.isEmpty else { fail("Incomplete app bundle.") }

// The checked-in MIT notice wraps the upstream license for readability.
func words(_ path: String) -> [Substring] {
    String(decoding: bytes(path), as: UTF8.self).split(whereSeparator: \.isWhitespace)
}
guard words("Resources/GRDB-LICENSE.txt") == words(".build/checkouts/GRDB.swift/LICENSE") else {
    fail("Update the GRDB license to match the pinned dependency.")
}

let program = bytes("\(bundle)/\(binary)")
let folder = "Sources/\(executable)/Migrations"
let migrations = try files.contentsOfDirectory(atPath: folder).filter { $0.hasSuffix(".sql") }
guard !migrations.isEmpty else { fail("Expected at least one migration.") }
for file in migrations where program.range(of: bytes("\(folder)/\(file)")) == nil {
    fail("Missing embedded migration \(file).")
}
