import XCTest
@testable import xcstrings_audit

final class AuditTests: XCTestCase {

    // A small catalog: "hello" fully translated, "bye" missing in German,
    // "debug.flag" marked as don't-translate and half-missing on purpose.
    let sample = """
    {
      "sourceLanguage": "en",
      "version": "1.0",
      "strings": {
        "hello": {
          "localizations": {
            "en": { "stringUnit": { "state": "translated", "value": "Hello" } },
            "it": { "stringUnit": { "state": "translated", "value": "Ciao" } },
            "de": { "stringUnit": { "state": "translated", "value": "Hallo" } }
          }
        },
        "bye": {
          "localizations": {
            "en": { "stringUnit": { "state": "translated", "value": "Bye" } },
            "it": { "stringUnit": { "state": "needs_review", "value": "Ciao ciao" } }
          }
        },
        "debug.flag": {
          "shouldTranslate": false,
          "localizations": {
            "en": { "stringUnit": { "state": "translated", "value": "DEBUG" } }
          }
        }
      }
    }
    """

    func makeCatalog() throws -> Catalog {
        try JSONDecoder().decode(Catalog.self, from: Data(sample.utf8))
    }

    func testDecoding() throws {
        let catalog = try makeCatalog()
        XCTAssertEqual(catalog.sourceLanguage, "en")
        XCTAssertEqual(catalog.strings.count, 3)
    }

    func testMissingIsDetected() throws {
        let result = audit(catalog: try makeCatalog(), file: "test", onlyLanguages: [])
        let german = result.languages.first { $0.language == "de" }
        XCTAssertEqual(german?.missing, ["bye"])
    }

    func testNeedsReviewIsNotMissing() throws {
        let result = audit(catalog: try makeCatalog(), file: "test", onlyLanguages: [])
        let italian = result.languages.first { $0.language == "it" }
        XCTAssertEqual(italian?.needsReview, 1)
        XCTAssertEqual(italian?.missing.count, 0)
    }

    func testShouldTranslateFalseIsIgnored() throws {
        let result = audit(catalog: try makeCatalog(), file: "test", onlyLanguages: [])
        for language in result.languages {
            XCTAssertFalse(language.missing.contains("debug.flag"),
                           "\(language.language) should not report debug.flag")
        }
    }

    func testSourceLanguageIsNeverMissing() throws {
        let result = audit(catalog: try makeCatalog(), file: "test", onlyLanguages: [])
        let english = result.languages.first { $0.language == "en" }
        XCTAssertEqual(english?.missing.count, 0)
    }

    func testLanguageFilter() throws {
        let result = audit(catalog: try makeCatalog(), file: "test", onlyLanguages: ["it"])
        XCTAssertEqual(result.languages.map(\.language), ["it"])
    }
}
