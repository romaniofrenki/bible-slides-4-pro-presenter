// roundtrip <presentation|theme> <in> <out>
// Decodes <in> with the generated Swift types and writes the re-encoded bytes to <out>.
// Prints whether the file holds unknown fields anywhere: it decodes a second time with
// unknown fields discarded, and if that re-encodes to the same bytes, there were none.
import Foundation
import ProPresenterSchema
import SwiftProtobuf

func roundTrip<M: Message>(_: M.Type, _ bytes: Data) throws -> (kept: Data, discarded: Data) {
    var discard = BinaryDecodingOptions()
    discard.discardUnknownFields = true
    let kept: Data = try M(serializedBytes: bytes).serializedData()
    let discarded: Data = try M(serializedBytes: bytes, options: discard).serializedData()
    return (kept, discarded)
}

let args = CommandLine.arguments
guard args.count == 4, ["presentation", "theme"].contains(args[1]) else {
    FileHandle.standardError.write(Data("usage: roundtrip <presentation|theme> <in> <out>\n".utf8))
    exit(2)
}

let input = try Data(contentsOf: URL(fileURLWithPath: args[2]))
let result = args[1] == "presentation"
    ? try roundTrip(RVData_Presentation.self, input)
    : try roundTrip(RVData_Template.Document.self, input)
try result.kept.write(to: URL(fileURLWithPath: args[3]))

print("in \(input.count) B, out \(result.kept.count) B, unknown fields: \(result.discarded == input ? "none" : "present")")
