// Writes the built-in keys (SRC-13), scrambled, into the file the app reads:
//
//     printf 'youversion=%s\n' "$KEY" | scramble-keys <file>
//
// One `<service ID>=<key>` a line on the standard input (empty lines skipped), so no key is ever
// in a process's arguments. Prints nothing; on a bad line or no key at all it names the line's
// number (never its text), exits with 1 and writes nothing. The format is BuiltInKeyStore's.

import Foundation
import OnlineSources

func fail(_ message: String, status: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data("scramble-keys: \(message)\n".utf8))
    exit(status)
}

let arguments = CommandLine.arguments.dropFirst()
guard arguments.count == 1, let path = arguments.first else { fail("usage: scramble-keys <file>", status: 2) }

let input = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
var keys: [String: String] = [:]
for (number, line) in input.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
    let line = line.trimmingCharacters(in: .whitespacesAndNewlines)
    if line.isEmpty { continue }
    guard let equals = line.firstIndex(of: "=") else { fail("line \(number + 1) isn't <service ID>=<key>") }
    let (id, key) = (String(line[..<equals]), String(line[line.index(after: equals)...]))
    guard !id.isEmpty, !key.isEmpty else { fail("line \(number + 1) isn't <service ID>=<key>") }
    keys[id] = key
}
guard !keys.isEmpty else { fail("no key on the standard input") }

do {
    try BuiltInKeyStore.scrambled(keys).write(to: URL(fileURLWithPath: path), options: .atomic)
} catch {
    fail("can't write \(path)")
}
