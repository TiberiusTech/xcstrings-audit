import Foundation

// Minimal model of an .xcstrings string catalog. Only what the audit
// needs — the full format has more, but unknown fields just get ignored
// by Codable, which is exactly the right behavior for a linter.

struct Catalog: Decodable {
    let sourceLanguage: String
    let strings: [String: Entry]

    struct Entry: Decodable {
        let shouldTranslate: Bool?
        let extractionState: String?
        let localizations: [String: Localization]?
    }

    struct Localization: Decodable {
        let stringUnit: StringUnit?
        let variations: Variations?
    }

    /// Plural ("one"/"other"/…) and device ("iphone"/"ipad"/…) variants.
    /// Each variant is itself a Localization, so this nests — in practice
    /// one level deep.
    struct Variations: Decodable {
        let plural: [String: Localization]?
        let device: [String: Localization]?
    }

    struct StringUnit: Decodable {
        let state: String
        let value: String?
    }

    static func load(from url: URL) throws -> Catalog {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Catalog.self, from: data)
    }
}

/// The three states the audit cares about, collapsed from whatever the
/// catalog says. A plural group is only as translated as its worst variant.
enum UnitState {
    case translated
    case needsReview
    case missing

    static func of(_ localization: Catalog.Localization) -> UnitState {
        if let unit = localization.stringUnit {
            return of(unit)
        }
        if let variations = localization.variations {
            let variants = (variations.plural.map(Array.init) ?? [])
                + (variations.device.map(Array.init) ?? [])
            guard !variants.isEmpty else { return .missing }
            let states = variants.map { UnitState.of($0.value) }
            if states.contains(.missing) { return .missing }
            if states.contains(.needsReview) { return .needsReview }
            return .translated
        }
        return .missing
    }

    static func of(_ unit: Catalog.StringUnit) -> UnitState {
        switch unit.state {
        case "translated": return .translated
        case "needs_review": return .needsReview
        default: return .missing // "new", "stale", anything future
        }
    }
}
