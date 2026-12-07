import Foundation
import SlidesCore

/// `make --preset <file>` (TH-4): one saved mapping, read from a JSON file, used for the run's
/// language count instead of the built-in preset.
extension MakeCommand {
    /// A preset file as read: the mapping and, for a `StoredPreset`, the language count it serves.
    struct PresetFile {
        var name: String
        var preset: SlotPreset
        /// Nil for a bare `SlotPreset`, which says nothing about it.
        var languages: Int?

        /// Reads a `StoredPreset` (a JSON object with a `preset` key) or a bare `SlotPreset`. A
        /// file that can't be read or decoded is a failure that says what is wrong and where.
        init(contentsOf file: URL) throws(Failure) {
            guard let data = try? Data(contentsOf: file) else {
                throw Failure(message: "--preset: can't read the preset file \"\(file.lastPathComponent)\"")
            }
            func unusable(_ why: String) -> Failure {
                Failure(message: "--preset: the preset file \"\(file.lastPathComponent)\" can't be used: \(why)")
            }
            guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw unusable("it isn't a JSON object")
            }
            do {
                if object["preset"] != nil {
                    let stored = try JSONDecoder().decode(StoredPreset.self, from: data)
                    self.init(name: stored.name, preset: stored.preset, languages: stored.languages)
                } else {
                    let preset = try JSONDecoder().decode(SlotPreset.self, from: data)
                    self.init(name: preset.name, preset: preset, languages: nil)
                }
            } catch let error as DecodingError {
                throw unusable(Self.describe(error))
            } catch {
                throw unusable(error.localizedDescription)
            }
        }

        private init(name: String, preset: SlotPreset, languages: Int?) {
            self.name = name
            self.preset = preset
            self.languages = languages
        }

        /// The mapping for a run of `languages` over `theme`: a stored preset for another count,
        /// or a mapping that isn't usable, is a failure with the check's sentences. Returns the
        /// check's notes, as the report prints them.
        func notes(languages: Int, theme: Theme, themeName: String) throws(Failure) -> [String] {
            if let own = self.languages, own != languages {
                throw Failure(message: "--preset: the preset \"\(name)\" is for \(own) languages, but this run shows \(languages)")
            }
            let check = preset.check(in: theme, languages: languages)
            guard check.isUsable else {
                throw Failure(message: "--preset: the preset \"\(name)\" doesn't fit \(Explanation.themeFile(themeName)): "
                    + check.problems.map { $0.sentence(themeFile: themeName) }.joined(separator: "; "))
            }
            return check.notes.map { "note: --preset: \($0.sentence)" }
        }

        /// What is wrong and where, the place written as `preset.boxes[0].role`.
        private static func describe(_ error: DecodingError) -> String {
            func place(_ path: [any CodingKey]) -> String {
                path.reduce("") { written, key in
                    if let index = key.intValue { return written + "[\(index)]" }
                    return written.isEmpty ? key.stringValue : written + "." + key.stringValue
                }
            }
            return switch error {
            case .keyNotFound(let key, let context): "\"\(place(context.codingPath + [key]))\" is missing"
            case .valueNotFound(_, let context): "\"\(place(context.codingPath))\" has no value"
            case .typeMismatch(_, let context): "\"\(place(context.codingPath))\" has the wrong type"
            case .dataCorrupted(let context) where context.codingPath.isEmpty: "it isn't a preset"
            case .dataCorrupted(let context): "\"\(place(context.codingPath))\" isn't valid"
            @unknown default: "it isn't a preset"
            }
        }
    }
}
