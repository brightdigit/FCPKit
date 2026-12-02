//
//  FCPKitDemoToolCommand.swift
//  FCPKit
//
//  Created by Leo Dion.
//  Copyright © 2026 BrightDigit.
//
//  Permission is hereby granted, free of charge, to any person
//  obtaining a copy of this software and associated documentation
//  files (the "Software"), to deal in the Software without
//  restriction, including without limitation the rights to use,
//  copy, modify, merge, publish, distribute, sublicense, and/or
//  sell copies of the Software, and to permit persons to whom the
//  Software is furnished to do so, subject to the following
//  conditions:
//
//  The above copyright notice and this permission notice shall be
//  included in all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
//  EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES
//  OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
//  NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
//  HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
//  WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
//  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
//  OTHER DEALINGS IN THE SOFTWARE.
//

import FCPKit
import FCPKitDemo
import Foundation

/// Writes the presentation demo, prints its paths, and optionally imports it
/// into Final Cut Pro: `swift run FCPKitDemoTool [output-directory] [--open]`.
///
/// The output directory defaults to `fcpkit-demo/` at the package root,
/// found from this file's path, so `swift run` and Xcode's Run (which
/// starts in DerivedData) write to the same place, with no arguments.
///
/// Each run names the project `FCPKit Presentation <timestamp>` and the
/// event `FCPKit Demo <timestamp>`, so repeated imports never clash with an
/// earlier one. The .fcpxml, media and
/// project name are always printed. `--open` also opens the file in Final
/// Cut Pro, which asks which library to import into (even with no
/// `<library location>`), then waits for the project to appear.
///
/// The entry point lives here rather than in the library: output path,
/// naming, and importing are this tool's policy, not something
/// `PresentationDocument` should decide for every consumer.
@main
@MainActor
internal enum FCPKitDemoToolCommand {
  /// Writes `presentation.fcpxml` and its media, prints them, and with
  /// `--open` imports the file.
  internal static func main() async throws {
    let options = DemoToolOptions(arguments: Array(CommandLine.arguments.dropFirst()))
    try FileManager.default.createDirectory(
      at: options.directory,
      withIntermediateDirectories: true
    )
    let output = options.directory.appending(path: "presentation.fcpxml")
    let image = try copyMedia(PresentationDocument.placeholderImageURL, into: options.directory)
    let stamp = timestamp()
    let project = "FCPKit Presentation \(stamp)"
    let document = PresentationDocument(projectName: project, imageURL: image)
    var model = try document.export()
    // Name the (otherwise "Untitled") event per run too, so a re-import
    // lands in its own event instead of merging into an earlier one.
    for index in model.library?.events?.indices ?? 0..<0 {
      model.library?.events?[index].name = "FCPKit Demo \(stamp)"
    }
    try FCPXMLParser().write(model, to: output)
    print("wrote   \(output.path)")
    print("media   \(image.path)")
    print("project \(project)")

    guard options.open else {
      print("Import it in Final Cut Pro (File > Import > XML), or rerun with --open.")
      return
    }
    #if canImport(AppKit)
      print("Opening in Final Cut Pro; choose a library when it asks…")
      let library = try await FinalCutImporter.importDocument(output, project: project)
      print("imported into library \(library)")
    #else
      print("Importing needs macOS and Final Cut Pro; import the file by hand.")
    #endif
  }

  /// Copies `source` into `presentation-media/` in `directory`, replacing an
  /// earlier copy, so the document never references `.build`.
  private static func copyMedia(_ source: URL, into directory: URL) throws -> URL {
    let folder = directory.appending(path: "presentation-media", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let destination = folder.appending(path: source.lastPathComponent)
    if FileManager.default.fileExists(atPath: destination.path) {
      try FileManager.default.removeItem(at: destination)
    }
    try FileManager.default.copyItem(at: source, to: destination)
    return destination
  }

  /// A sortable local timestamp safe for Final Cut Pro names.
  private static func timestamp() -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
    return formatter.string(from: Date())
  }
}
