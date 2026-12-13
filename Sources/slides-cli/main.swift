import Foundation
import SlidesCLI

let result = await SlidesTool.run(Array(CommandLine.arguments.dropFirst()), environment: .live)
FileHandle.standardOutput.write(Data(result.stdout.utf8))
FileHandle.standardError.write(Data(result.stderr.utf8))
exit(result.exitCode)
