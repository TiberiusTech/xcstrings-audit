import Foundation

// xcstrings-audit — find missing translations in Xcode string catalogs.
//
//   xcstrings-audit [options] <file-or-directory> ...
//
//   --lang it,de    only check these languages
//   --verbose       list every missing key
//   --strict        exit 1 if anything is missing (for CI)

var strict = false
var verbose = false
var onlyLanguages = Set<String>()
var paths: [String] = []

var arguments = Array(CommandLine.arguments.dropFirst())
while !arguments.isEmpty {
    let arg = arguments.removeFirst()
    switch arg {
    case "--strict":
        strict = true
    case "--verbose", "-v":
        verbose = true
    case "--lang":
        guard !arguments.isEmpty else {
            FileHandle.standardError.write(Data("error: --lang needs a value, e.g. --lang it,de\n".utf8))
            exit(2)
        }
        onlyLanguages = Set(arguments.removeFirst().split(separator: ",").map(String.init))
    case "--help", "-h":
        print("usage: xcstrings-audit [--strict] [--verbose] [--lang it,de] <file-or-directory> ...")
        exit(0)
    default:
        paths.append(arg)
    }
}

if paths.isEmpty {
    paths = ["."]
}

// Collect .xcstrings files: accept them directly, or walk directories.
var files: [URL] = []
for path in paths {
    let url = URL(fileURLWithPath: path)
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
        FileHandle.standardError.write(Data("error: no such file: \(path)\n".utf8))
        exit(2)
    }
    if isDirectory.boolValue {
        let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)
        while let item = enumerator?.nextObject() as? URL {
            if item.pathExtension == "xcstrings" {
                files.append(item)
            }
        }
    } else {
        files.append(url)
    }
}

if files.isEmpty {
    print("No .xcstrings files found.")
    exit(0)
}

var totalMissing = 0
for file in files.sorted(by: { $0.path < $1.path }) {
    do {
        let catalog = try Catalog.load(from: file)
        let result = audit(catalog: catalog, file: file.lastPathComponent, onlyLanguages: onlyLanguages)
        printReport(result, verbose: verbose)
        totalMissing += result.missingCount
    } catch {
        FileHandle.standardError.write(Data("error: could not read \(file.path): \(error.localizedDescription)\n".utf8))
        exit(2)
    }
}

if totalMissing > 0 {
    print("\n\(totalMissing) missing translation\(totalMissing == 1 ? "" : "s") in total.")
    if strict { exit(1) }
} else {
    print("\nAll translations present.")
}
