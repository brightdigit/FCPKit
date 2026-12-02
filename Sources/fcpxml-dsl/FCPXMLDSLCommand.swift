//
//  FCPXMLDSLCommand.swift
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
import Foundation

@main
internal enum FCPXMLDSLCommand {
  internal static func main() async {
    do {
      try await run(Array(CommandLine.arguments.dropFirst()))
    } catch {
      FileHandle.standardError.write(
        Data("fcpxml-dsl: \(error.localizedDescription)\n".utf8)
      )
      printUsage()
      Foundation.exit(2)
    }
  }

  private static func run(_ arguments: [String]) async throws {
    if arguments.contains("-h") || arguments.contains("--help") {
      printUsage()
      return
    }
    guard !arguments.isEmpty else {
      // No arguments (e.g. Run in Xcode): export the presentation demo, which
      // needs no media, to its default `presentation-export/` output and
      // auto-open it in Final Cut Pro.
      let written = try await export(kind: "presentation", positionals: [], options: [:])
      try openExported(written)
      return
    }
    var rest = Array(arguments.dropFirst())
    switch arguments.first {
    case "export":
      try await runExport(rest)
    case "verify-import":
      let options = try parseOptions(&rest)
      try await verifyImport(positionals: rest, options: options)
    default:
      throw FCPXMLDSLCommandError.usage
    }
  }

  /// Exports the named document and returns the written file URL.
  @discardableResult
  internal static func export(
    kind: String,
    positionals: [String],
    options: [String: String]
  ) async throws -> URL {
    #if canImport(AVFoundation)
      let version = FCPXMLVersion(options["version"] ?? "1.14")
      // Timestamped by default so repeated imports never clash.
      let projectName = options["project"] ?? "\(defaultProjectName(for: kind)) \(runTimestamp)"
      switch kind {
      case "transitions":
        return try await exportTransitionsCommand(
          positionals,
          projectName: projectName,
          version: version
        )
      case "titles":
        return try await exportTitlesCommand(
          positionals,
          projectName: projectName,
          titleText: options["text"] ?? "Title",
          version: version
        )
      case "rgb":
        return try await exportRGBCommand(positionals, projectName: projectName, version: version)
      case "presentation":
        return try await exportPresentationCommand(
          positionals,
          projectName: projectName,
          version: version
        )
      default:
        throw FCPXMLDSLCommandError.usage
      }
    #else
      throw FCPXMLDSLCommandError.unsupportedPlatform
    #endif
  }

  #if canImport(AVFoundation)
    private static func exportTransitionsCommand(
      _ positionals: [String],
      projectName: String,
      version: FCPXMLVersion
    ) async throws -> URL {
      guard positionals.count >= 2 else {
        throw FCPXMLDSLCommandError.usage
      }
      let output = URL(
        fileURLWithPath: positionals.count > 2 ? positionals[2] : "transitions.fcpxml"
      )
      try await exportTransitions(
        left: URL(fileURLWithPath: positionals[0]),
        right: URL(fileURLWithPath: positionals[1]),
        output: output,
        projectName: projectName,
        version: version
      )
      return output
    }

    private static func exportTitlesCommand(
      _ positionals: [String],
      projectName: String,
      titleText: String,
      version: FCPXMLVersion
    ) async throws -> URL {
      guard positionals.count >= 1 else {
        throw FCPXMLDSLCommandError.usage
      }
      let output = URL(fileURLWithPath: positionals.count > 1 ? positionals[1] : "titles.fcpxml")
      try await exportTitles(
        media: URL(fileURLWithPath: positionals[0]),
        output: output,
        projectName: projectName,
        titleText: titleText,
        version: version
      )
      return output
    }

    private static func exportRGBCommand(
      _ positionals: [String],
      projectName: String,
      version: FCPXMLVersion
    ) async throws -> URL {
      let output = URL(fileURLWithPath: positionals.first ?? "rgb.fcpxml")
      try await exportRGB(
        output: output,
        projectName: projectName,
        version: version
      )
      return output
    }

    private static func exportPresentationCommand(
      _ positionals: [String],
      projectName: String,
      version: FCPXMLVersion
    ) async throws -> URL {
      let output =
        positionals.first.map { URL(fileURLWithPath: $0).standardizedFileURL }
        ?? defaultPresentationOutput
      try await exportPresentation(
        output: output,
        projectName: projectName,
        version: version
      )
      return output
    }
  #endif
}
