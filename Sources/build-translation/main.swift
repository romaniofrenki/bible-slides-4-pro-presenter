// Builds one translation's data file from its recipe and its folder of USFM files:
//
//     swift run build-translation <recipe.json> <usfm-folder> <output.json>
//
// Prints what it built; on any error prints it and exits with 1, writing nothing.

import Foundation
import TranslationTools

let arguments = CommandLine.arguments.dropFirst()
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: build-translation <recipe.json> <usfm-folder> <output.json>\n".utf8))
    exit(2)
}
let recipeFile = URL(fileURLWithPath: arguments[1])
let usfmFolder = URL(fileURLWithPath: arguments[2], isDirectory: true)
let outputFile = URL(fileURLWithPath: arguments[3])

do {
    let recipe = try TranslationRecipe(decoding: Data(contentsOf: recipeFile))
    let data = try TranslationBuilder.build(recipe: recipe, usfmFolder: usfmFolder)
    let bytes = try data.encoded()
    try bytes.write(to: outputFile, options: .atomic)

    let chapters = data.books.flatMap(\.chapters)
    let verses = chapters.map { $0.dropFirst().compactMap { $0 }.count }.reduce(0, +)
    let titles = chapters.compactMap { $0.first ?? nil }.count
    print("\(data.info.id): \(data.books.count) books, \(chapters.count) chapters, \(verses) verses, \(titles) titles")
    print("wrote \(bytes.count) bytes to \(outputFile.path)")
} catch {
    FileHandle.standardError.write(Data("build-translation: \(error)\n".utf8))
    exit(1)
}
