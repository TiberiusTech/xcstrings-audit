import Foundation

// xcstrings-audit — find missing translations in Xcode string catalogs.
//
//   xcstrings-audit [options] <file-or-directory> ...
//
//   --lang it,de        only check these languages
//   --verbose, -v       list every missing / stale key
//   --strict            exit 1 if anything is missing (for CI)
//   --min-coverage N    exit 1 if any language is below N% translated
//   --json              machine-readable output instead of the table

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(2)
}

var strict = false
var verbose = false
var json = false
var minCoverage: Int?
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
    case "--json":
        json = true
    case "--lang":
        guard !arguments.isEmpty else { fail("--lang needs a value, e.g. --lang it,de") }
        onlyLanguages = Set(arguments.removeFirst().split(separator: ",").map(String.init))
    case "--min-coverage":
        guard !arguments.isEmpty, let value = Int(arguments.removeFirst()), (0...100).contains(value)
        else { fail("--min-coverage needs a number between 0 and 100") }
        minCoverage = value
    case "--help", "-h":
        print("usage: xcstrings-audit [--strict] [--verbose] [--json] [--min-coverage N] [--lang it,de] <path> ...")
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
        fail("no such file: \(path)")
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

var results: [AuditResult] = []
for file in files.sorted(by: { $0.path < $1.path }) {
    do {
        let catalog = try Catalog.load(from: file)
        results.append(audit(catalog: catalog, file: file.lastPathComponent,
                             onlyLanguages: onlyLanguages))
    } catch {
        fail("could not read \(file.path): \(error.localizedDescription)")
    }
}

if json {
    printJSON(results)
} else {
    for result in results {
        printReport(result, verbose: verbose)
    }
}

let totalMissing = results.reduce(0) { $0 + $1.missingCount }
let worstCoverage = results.map(\.minimumPercent).min() ?? 100

var failing = false
if strict && totalMissing > 0 { failing = true }
if let minCoverage, worstCoverage < minCoverage { failing = true }

if !json {
    if totalMissing > 0 {
        print("\n\(totalMissing) missing translation\(totalMissing == 1 ? "" : "s") in total.")
    } else {
        print("\nAll translations present.")
    }
    if let minCoverage {
        print("Lowest language coverage: \(worstCoverage)% (threshold \(minCoverage)%).")
    }
}

exit(failing ? 1 : 0)
