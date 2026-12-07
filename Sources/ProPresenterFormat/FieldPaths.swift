import SwiftProtobuf

/// The field paths a message sets, read from its text form: `actions.label.text` for the
/// label text of a cue's action. A repeated field gives one path for all its entries, and
/// a set message field gives its own path even when empty (`hot_key`).
///
/// An unknown field appears under its number (`actions.label.999`): the text form prints the
/// fields the schema doesn't know too.
enum FieldPaths {
    static func of(_ message: some Message) -> Set<String> {
        var paths = Set<String>()
        var stack: [String] = []
        // One field per line: the text form escapes line breaks inside strings and bytes.
        for line in message.textFormatString().split(separator: "\n") {
            let field = line.drop { $0 == " " }
            if field == "}" {
                stack.removeLast()
                continue
            }
            let name = String(field.prefix { $0 != " " && $0 != ":" })
            paths.insert((stack + [name]).joined(separator: "."))
            if field.dropFirst(name.count) == " {" { stack.append(name) }
        }
        return paths
    }

    /// Whether a path goes through a field the schema doesn't know (a number).
    static func isUnknown(_ path: String) -> Bool {
        path.split(separator: ".").contains { $0.allSatisfy(\.isNumber) }
    }
}
