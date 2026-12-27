import Foundation
import Testing

/// Reads the app and widget folders of the repository and checks their translations.
@Suite struct LocalizationTests {
    private static let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../..").standardizedFileURL
    private static let languages = ["en", "tr", "de", "es"]

    private func table(_ target: String, _ language: String, _ name: String = "Localizable") throws -> [String: String] {
        let data = try Data(contentsOf: Self.root.appending(path: "\(target)/\(language).lproj/\(name).strings"))
        return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }

    private func placeholders(_ text: String) -> [String] {
        text.matches(of: /%(?:\d+\$)?(lld|@)/).map { String($0.1) }.sorted()
    }

    @Test(arguments: ["Yolvakti", "YolvaktiWidget"], languages)
    func everyLanguageIsComplete(target: String, language: String) throws {
        let english = try table(target, "en"), translated = try table(target, language)
        #expect(Set(english.keys).symmetricDifference(translated.keys).isEmpty)
        for (key, value) in translated {
            #expect(!value.trimmingCharacters(in: .whitespaces).isEmpty, "Empty: \(key)")
            #expect(placeholders(key) == placeholders(value), "Placeholders differ: \(key)")
        }
    }

    @Test(arguments: languages)
    func permissionTextsExist(language: String) throws {
        let texts = try table("Yolvakti", language, "InfoPlist")
        #expect(texts["NSLocationUsageDescription"]?.isEmpty == false)
        #expect(texts["NSLocationWhenInUseUsageDescription"]?.isEmpty == false)
    }

    /// Catches a new text that was added to the code but not to the translations.
    @Test(arguments: ["Yolvakti", "YolvaktiWidget"])
    func everyTextInTheCodeIsTranslated(target: String) throws {
        let known = Set(try table(target, "en").keys.map { $0.replacing(/%(lld|@)/, with: "%") })
        let folder = Self.root.appending(path: target)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter { $0.pathExtension == "swift" }
        var found = 0
        for file in files {
            let code = try String(contentsOf: file, encoding: .utf8)
            for match in code.matches(of: /(?:\bText\(|String\(localized: |\bPicker\(|\.accessibilityLabel\(|\.description\(|title: |prompt: )"/) {
                guard let text = literal(code[match.range.upperBound...]), !text.isEmpty else { continue }
                found += 1
                #expect(known.contains(text), "Not translated in \(file.lastPathComponent): \(text)")
            }
        }
        #expect(found > 0)
    }

    /// The string literal at the start of `code`, with every interpolation replaced by "%".
    private func literal(_ code: Substring) -> String? {
        var text = "", depth = 0, rest = code
        while let character = rest.popFirst() {
            if depth > 0 {
                if character == "(" { depth += 1 } else if character == ")" { depth -= 1 }
            } else if character == "\\" {
                guard rest.popFirst() == "(" else { return nil }
                text += "%"
                depth = 1
            } else if character == "\"" {
                return text
            } else {
                text.append(character)
            }
        }
        return nil
    }
}
