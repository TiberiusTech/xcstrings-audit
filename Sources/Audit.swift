import Foundation

struct LanguageResult {
    let language: String
    var translated = 0
    var needsReview = 0
    var missing: [String] = []

    var total: Int { translated + needsReview + missing.count }

    var percent: Int {
        guard total > 0 else { return 100 }
        return translated * 100 / total
    }
}

struct AuditResult {
    let file: String
    let sourceLanguage: String
    var languages: [LanguageResult]

    var missingCount: Int {
        languages.reduce(0) { $0 + $1.missing.count }
    }
}

func audit(catalog: Catalog, file: String, onlyLanguages: Set<String>) -> AuditResult {
    // Keys the developer marked as "don't translate" are not the
    // translator's problem, so they don't count against any language.
    let keys = catalog.strings.filter { $0.value.shouldTranslate != false }

    // The language list is whatever appears anywhere in the catalog.
    // A language that exists for even one key is expected for all of them.
    var languages = Set<String>()
    for entry in keys.values {
        if let localizations = entry.localizations {
            languages.formUnion(localizations.keys)
        }
    }
    languages.insert(catalog.sourceLanguage)
    if !onlyLanguages.isEmpty {
        languages.formIntersection(onlyLanguages)
    }

    var results: [LanguageResult] = []
    for language in languages.sorted() {
        var result = LanguageResult(language: language)
        for (key, entry) in keys {
            guard let unit = entry.localizations?[language]?.stringUnit else {
                // In the source language a key with no explicit entry just
                // falls back to the key itself — that's normal, not missing.
                if language == catalog.sourceLanguage {
                    result.translated += 1
                } else if entry.localizations?[language] != nil {
                    // Plural variations etc. — present, count as translated.
                    result.translated += 1
                } else {
                    result.missing.append(key)
                }
                continue
            }
            switch unit.state {
            case "translated":
                result.translated += 1
            case "needs_review":
                result.needsReview += 1
            default: // "new", "stale", anything future
                result.missing.append(key)
            }
        }
        result.missing.sort()
        results.append(result)
    }

    return AuditResult(file: file, sourceLanguage: catalog.sourceLanguage, languages: results)
}

func printReport(_ result: AuditResult, verbose: Bool) {
    print("\n\(result.file)  (source: \(result.sourceLanguage))")
    for lang in result.languages {
        let bar = String(repeating: "#", count: lang.percent / 5)
            + String(repeating: ".", count: 20 - lang.percent / 5)
        var line = "  \(lang.language.padding(toLength: 8, withPad: " ", startingAt: 0)) [\(bar)] \(lang.percent)%  \(lang.translated)/\(lang.total)"
        if lang.needsReview > 0 {
            line += "  (\(lang.needsReview) to review)"
        }
        print(line)
        if verbose && !lang.missing.isEmpty {
            for key in lang.missing {
                print("           missing: \(key)")
            }
        }
    }
}
