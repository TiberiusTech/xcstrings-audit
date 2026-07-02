import Foundation

struct LanguageResult: Encodable {
    let language: String
    var translated = 0
    var needsReview = 0
    var missing: [String] = []

    var total: Int { translated + needsReview + missing.count }

    var percent: Int {
        guard total > 0 else { return 100 }
        return translated * 100 / total
    }

    enum CodingKeys: String, CodingKey {
        case language, translated, needsReview, missing, total, percent
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(language, forKey: .language)
        try container.encode(translated, forKey: .translated)
        try container.encode(needsReview, forKey: .needsReview)
        try container.encode(missing, forKey: .missing)
        try container.encode(total, forKey: .total)
        try container.encode(percent, forKey: .percent)
    }
}

struct AuditResult: Encodable {
    let file: String
    let sourceLanguage: String
    var languages: [LanguageResult]
    /// Keys Xcode marked as stale: the string is still in the catalog but
    /// no longer found in code. Dead weight for every translator.
    var staleKeys: [String]

    var missingCount: Int {
        languages.reduce(0) { $0 + $1.missing.count }
    }

    var minimumPercent: Int {
        languages.map(\.percent).min() ?? 100
    }
}

func audit(catalog: Catalog, file: String, onlyLanguages: Set<String>) -> AuditResult {
    // Two kinds of keys are not the translator's problem: ones marked
    // "don't translate", and stale ones (still in the catalog but no
    // longer in code — translating those is pure waste). Neither counts
    // against any language; stale keys get their own report line.
    let keys = catalog.strings.filter {
        $0.value.shouldTranslate != false && $0.value.extractionState != "stale"
    }

    let staleKeys = catalog.strings
        .filter { $0.value.extractionState == "stale" }
        .map(\.key)
        .sorted()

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
            guard let localization = entry.localizations?[language] else {
                // In the source language a key with no explicit entry just
                // falls back to the key itself — that's normal, not missing.
                if language == catalog.sourceLanguage {
                    result.translated += 1
                } else {
                    result.missing.append(key)
                }
                continue
            }
            switch UnitState.of(localization) {
            case .translated: result.translated += 1
            case .needsReview: result.needsReview += 1
            case .missing: result.missing.append(key)
            }
        }
        result.missing.sort()
        results.append(result)
    }

    return AuditResult(file: file, sourceLanguage: catalog.sourceLanguage,
                       languages: results, staleKeys: staleKeys)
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
    if !result.staleKeys.isEmpty {
        print("  stale keys no longer used in code: \(result.staleKeys.count)")
        if verbose {
            for key in result.staleKeys {
                print("           stale: \(key)")
            }
        }
    }
}

func printJSON(_ results: [AuditResult]) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    if let data = try? encoder.encode(results), let json = String(data: data, encoding: .utf8) {
        print(json)
    }
}
