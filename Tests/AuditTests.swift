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

final class VariationsAndStaleTests: XCTestCase {

    let pluralSample = """
    {
      "sourceLanguage": "en",
      "version": "1.0",
      "strings": {
        "items.count": {
          "localizations": {
            "en": { "variations": { "plural": {
              "one":   { "stringUnit": { "state": "translated", "value": "%d item" } },
              "other": { "stringUnit": { "state": "translated", "value": "%d items" } }
            } } },
            "it": { "variations": { "plural": {
              "one":   { "stringUnit": { "state": "translated", "value": "%d elemento" } },
              "other": { "stringUnit": { "state": "new", "value": "" } }
            } } }
          }
        },
        "old.key": {
          "extractionState": "stale",
          "localizations": {
            "en": { "stringUnit": { "state": "translated", "value": "Old" } }
          }
        }
      }
    }
    """

    func catalog() throws -> Catalog {
        try JSONDecoder().decode(Catalog.self, from: Data(pluralSample.utf8))
    }

    func testCompletePluralGroupCountsAsTranslated() throws {
        let result = audit(catalog: try catalog(), file: "t", onlyLanguages: ["en"])
        XCTAssertEqual(result.languages.first?.missing.count, 0)
    }

    func testPluralGroupWithMissingVariantIsMissing() throws {
        let result = audit(catalog: try catalog(), file: "t", onlyLanguages: ["it"])
        XCTAssertEqual(result.languages.first?.missing, ["items.count"])
    }

    func testStaleKeysReported() throws {
        let result = audit(catalog: try catalog(), file: "t", onlyLanguages: [])
        XCTAssertEqual(result.staleKeys, ["old.key"])
    }

    func testMinimumPercent() throws {
        let result = audit(catalog: try catalog(), file: "t", onlyLanguages: [])
        // With the stale key excluded, Italian has one key and misses it:
        // 0%. English is full: 100%. The minimum drives --min-coverage.
        XCTAssertEqual(result.minimumPercent, 0)
    }

    func testJSONEncodes() throws {
        let result = audit(catalog: try catalog(), file: "t", onlyLanguages: [])
        let data = try JSONEncoder().encode([result])
        let object = try JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        XCTAssertEqual(object?.first?["file"] as? String, "t")
        XCTAssertNotNil(object?.first?["languages"])
    }
}
