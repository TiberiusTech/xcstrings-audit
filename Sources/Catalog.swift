import Foundation

// Minimal model of an .xcstrings string catalog. Only the fields the audit
// needs — the real format has more (variations, substitutions, ...) but we
// treat anything with a localization entry as "present" and only look at
// stringUnit.state when there is one.

struct Catalog: Decodable {
    let sourceLanguage: String
    let strings: [String: Entry]

    struct Entry: Decodable {
        let shouldTranslate: Bool?
        let localizations: [String: Localization]?
    }

    struct Localization: Decodable {
        let stringUnit: StringUnit?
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
