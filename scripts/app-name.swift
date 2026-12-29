#!/usr/bin/env swift
import Foundation

let root = URL(fileURLWithPath: #filePath).resolvingSymlinksInPath()
    .deletingLastPathComponent().deletingLastPathComponent()

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

func read(_ path: String) -> String {
    let url = root.appending(path: path)
    guard url.resolvingSymlinksInPath().path == url.path,
        (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
        let contents = try? String(contentsOf: url, encoding: .utf8)
    else { fail("Expected a readable file without symbolic links at \(path).") }
    return contents
}

func validate(_ name: String) {
    // The same name is a path component, menu label, XML value and Markdown text.
    guard name.utf8.count <= 251,
        name.range(of: #"\A[\p{L}\p{N}]+([ -][\p{L}\p{N}]+)*\z"#, options: .regularExpression)
            != nil
    else { fail("Use letters and digits separated by single spaces or hyphens.") }
}

let product = "Clockwise"
let identifier = "com.github.verrchu.clockwise"
let info = read("Info.plist")
guard
    let fields = try? PropertyListSerialization.propertyList(
        from: Data(info.utf8), format: nil) as? [String: Any],
    let current = fields["CFBundleDisplayName"] as? String,
    fields["CFBundleName"] as? String == current,
    fields["CFBundleIdentifier"] as? String == identifier,
    fields["CFBundleExecutable"] as? String == product,
    fields["CFBundleIconFile"] as? String == "\(product).icns",
    fields["CFBundlePackageType"] as? String == "APPL"
else { fail("Check the app name and stable identity in Info.plist.") }
validate(current)

let args = CommandLine.arguments.dropFirst()
if args == ["name"] {
    print(current)
    exit(0)
}

guard let mode = args.first, ["preview", "apply", "check"].contains(mode),
    args.count == 2 || (mode == "check" && args.count == 1)
else { fail("Usage: scripts/app-name.swift name | preview NAME | apply NAME | check [NAME]") }
let next = args.dropFirst().first ?? current
validate(next)
if mode == "check" && current != next {
    fail("Expected \(next) in Info.plist, found \(current).")
}

// A display name may contain spaces. Never infer Swift targets or the data domain from it.
let sources = "Sources/\(product)"
let tests = "Tests/\(product)Tests"
let icon = root.appending(path: "Resources/\(product).icns")
let package = read("Package.swift")
guard package.contains("name: \"\(product)\""),
    package.contains("name: \"\(product)Tests\""),
    read("\(sources)/\(product)App.swift").contains("class \(product)App:"),
    read("\(sources)/SessionStore.swift").contains("\"\(identifier)\""),
    read("\(tests)/AppWindowTests.swift").contains("@testable import \(product)"),
    icon.resolvingSymlinksInPath().path == icon.path,
    (try? icon.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
else { fail("Check the project identity and source paths in docs/renaming.md.") }
print("This tool changes the display name. Review the project identity separately.")
print("  Product \(product), \(sources), \(tests), Resources/\(product).icns")
print("  Bundle, preferences and Application Support use \(identifier)")

// Match only the named fields and current instructions. Common names can also occur in
// ordinary prose, links, code, the PR status context and earlier history entries.
let references = [
    (
        "Info.plist",
        [
            "<key>CFBundleDisplayName</key>\n    <string>@</string>",
            "<key>CFBundleName</key>\n    <string>@</string>",
        ]
    ),
    (
        "README.md",
        [
            "# @ for macOS\n", "**@ → Settings…**", "`~/Applications/@.app`",
            "Look for **@**,", "choose **Quit @**.", "`dist/@.app`",
        ]
    ),
    ("docs/database.md", ["# @ database\n", "title: @ · tracking.sqlite\n"]),
    ("CHANGELOG.md", ["# @ history\n"]),
]

var changes: [(path: String, before: String, after: String)] = []
for (path, patterns) in references {
    let before = read(path)
    var after = before
    for pattern in patterns {
        let old = pattern.replacingOccurrences(of: "@", with: current)
        let new = pattern.replacingOccurrences(of: "@", with: next)
        guard after.components(separatedBy: old).count == 2,
            !pattern.hasPrefix("# ") || after.hasPrefix(old)
        else {
            fail("Missing or ambiguous reference in \(path) for \(old). Check the file and tool.")
        }
        guard old == new || !after.contains(new) else {
            fail("An existing reference to \(next) in \(path) would make future renames ambiguous.")
        }
        after = after.replacingOccurrences(of: old, with: new)
    }
    if before != after { changes.append((path, before, after)) }
}
if changes.isEmpty {
    print("Verified \(current).app. No changes.")
    exit(0)
}

print("\(current).app → \(next).app")
for change in changes {
    print(change.path)
    let before = change.before.components(separatedBy: "\n")
    let after = change.after.components(separatedBy: "\n")
    for (old, new) in zip(before, after) where old != new {
        print("- \(old)\n+ \(new)")
    }
}
if mode == "apply" {
    for change in changes {
        let url = root.appending(path: change.path)
        guard FileManager.default.isWritableFile(atPath: url.path),
            FileManager.default.isWritableFile(atPath: url.deletingLastPathComponent().path)
        else { fail("Cannot update \(change.path). Check its permissions.") }
    }
    for change in changes {
        guard read(change.path) == change.before else {
            fail("\(change.path) changed during the rename. Review the diff before retrying.")
        }
        do {
            try change.after.write(
                to: root.appending(path: change.path), atomically: true, encoding: .utf8)
        } catch {
            fail(
                "Could not write \(change.path). Review git diff and see docs/renaming.md for recovery."
            )
        }
    }
    print("Review git diff and follow docs/renaming.md.")
}
