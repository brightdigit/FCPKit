//
//  FCPXMLDSLCommand+Options.swift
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

import Foundation

extension FCPXMLDSLCommand {
  /// Runs `export <kind> [positionals…] [--open] [--option value…]`.
  internal static func runExport(_ arguments: [String]) async throws {
    var rest = arguments
    guard !rest.isEmpty else {
      throw FCPXMLDSLCommandError.usage
    }
    let kind = rest.removeFirst()
    let shouldOpen = removeFlag("open", from: &rest)
    let options = try parseOptions(&rest)
    let written = try await export(kind: kind, positionals: rest, options: options)
    if shouldOpen {
      try openExported(written)
    }
  }
  /// Removes a boolean `--name` flag, returning whether it was present.
  private static func removeFlag(_ name: String, from arguments: inout [String]) -> Bool {
    let flag = "--\(name)"
    guard arguments.contains(flag) else {
      return false
    }
    arguments.removeAll { $0 == flag }
    return true
  }

  internal static func parseOptions(_ arguments: inout [String]) throws -> [String: String] {
    var values: [String: String] = [:]
    var index = 0
    while index < arguments.count {
      let token = arguments[index]
      guard token.hasPrefix("--") else {
        index += 1
        continue
      }
      guard index + 1 < arguments.count else {
        throw FCPXMLDSLCommandError.usage
      }
      values[String(token.dropFirst(2))] = arguments[index + 1]
      arguments.removeSubrange(index...(index + 1))
    }
    return values
  }

  internal static func defaultProjectName(for kind: String) -> String {
    switch kind {
    case "transitions":
      return "DSL Transitions"
    case "titles":
      return "DSL Titles"
    case "rgb":
      return "DSL RGB"
    case "presentation":
      return "FCPKit Presentation"
    default:
      return "DSL Export"
    }
  }
}
