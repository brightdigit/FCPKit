//
//  FinalCutImporter.swift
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

import FCPKitScripting
import Foundation

#if canImport(AppKit)
  import AppKit

  /// Imports an FCPXML file into Final Cut Pro and waits for its project.
  ///
  /// Opens the file with `NSWorkspace` (never `Process`) and polls the open
  /// libraries with `NSAppleScript`, which needs Automation permission for
  /// whatever launched the tool (Terminal or Xcode).
  @MainActor
  internal enum FinalCutImporter {
    /// Opens `url` in Final Cut Pro and returns the library `project` lands in.
    internal static func importDocument(
      _ url: URL,
      project: String,
      timeout: TimeInterval = 60
    ) async throws -> String {
      guard
        let app = NSWorkspace.shared.urlForApplication(
          withBundleIdentifier: FCPApplication.bundleIdentifier
        )
      else {
        throw FinalCutImportError.finalCutNotInstalled
      }
      _ = try await NSWorkspace.shared.open(
        [url],
        withApplicationAt: app,
        configuration: NSWorkspace.OpenConfiguration()
      )
      let deadline = Date().addingTimeInterval(timeout)
      while Date() < deadline {
        if let library = library(containing: project) {
          return library
        }
        try await Task.sleep(nanoseconds: 1_000_000_000)
      }
      throw FinalCutImportError.timedOut(project)
    }

    /// The name of the open library holding a project named `project`, if any.
    private static func library(containing project: String) -> String? {
      let source = """
        set out to ""
        tell application id "\(FCPApplication.bundleIdentifier)"
          repeat with lib in libraries
            repeat with ev in events of lib
              repeat with proj in projects of ev
                set out to out & (name of lib) & tab & (name of proj) & linefeed
              end repeat
            end repeat
          end repeat
        end tell
        return out
        """
      var error: NSDictionary?
      let output = NSAppleScript(source: source)?.executeAndReturnError(&error).stringValue ?? ""
      for line in output.split(separator: "\n") {
        let fields = line.split(separator: "\t", maxSplits: 1).map(String.init)
        if fields.count == 2, fields[1] == project {
          return fields[0]
        }
      }
      return nil
    }
  }
#endif
