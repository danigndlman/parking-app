import XCTest
@testable import ParkingCore

final class TranslationTests: XCTestCase {
    /// Reads the app's own text files, so a missing translation fails the tests.
    private func texts(_ language: String) throws -> [String: String] {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let file = root.appendingPathComponent("ParkAndRide/Resources/\(language).lproj/Localizable.strings")
        let content = try String(contentsOf: file, encoding: .utf8)
        var result: [String: String] = [:]
        for line in content.split(separator: "\n") {
            let parts = line.components(separatedBy: "\" = \"")
            guard parts.count == 2 else { continue }
            result[String(parts[0].dropFirst())] = String(parts[1].dropLast(2))
        }
        return result
    }

    private func placeholders(_ text: String) -> [String] {
        ["%d", "%@", "%.1f"].map { "\($0)x\(text.components(separatedBy: $0).count - 1)" }
    }

    func testEveryTextExistsInBothLanguages() throws {
        let hebrew = try texts("he")
        let english = try texts("en")
        for key in TextKey.allCases {
            let he = try XCTUnwrap(hebrew[key.rawValue], "Hebrew: \(key.rawValue)")
            let en = try XCTUnwrap(english[key.rawValue], "English: \(key.rawValue)")
            XCTAssertEqual(placeholders(he), placeholders(en), key.rawValue)
        }
        XCTAssertEqual(hebrew.count, TextKey.allCases.count)
        XCTAssertEqual(english.count, TextKey.allCases.count)
    }
}
