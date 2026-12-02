//
//  FCPXMLDSLCommand+PresentationLibrary.swift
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

extension FCPXMLDSLCommand {
  #if os(macOS)
    /// Top-level template entries left out of each copy: Final Cut Pro's
    /// lock, sync, and scratch files, which would make the copy look in use.
    private static let templateSkippedEntries: Set<String> = [
      ".lock", ".lock-dir", ".lock-info", "__Sync__", "__Temp",
    ]

    /// Copies the empty `template` library to a new
    /// `<name> <timestamp>.fcpbundle` in `directory`, skipping lock files.
    ///
    /// Final Cut Pro won't create a library from `<library location>`, so each
    /// export gets a fresh copy of a library the user made in Final Cut Pro.
    internal static func copyLibraryTemplate(
      _ template: URL,
      into directory: URL,
      name: String
    ) throws -> URL {
      var isDirectory: ObjCBool = false
      guard
        FileManager.default.fileExists(atPath: template.path, isDirectory: &isDirectory),
        isDirectory.boolValue
      else {
        throw FCPXMLDSLCommandError.missingLibraryTemplate(template.path)
      }
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      var library = directory.appendingPathComponent("\(name).fcpbundle", isDirectory: true)
      var suffix = 2
      while FileManager.default.fileExists(atPath: library.path) {
        library = directory.appendingPathComponent("\(name) \(suffix).fcpbundle", isDirectory: true)
        suffix += 1
      }
      try FileManager.default.createDirectory(at: library, withIntermediateDirectories: false)
      let entries = try FileManager.default.contentsOfDirectory(atPath: template.path)
      for entry in entries where !templateSkippedEntries.contains(entry) {
        // copyItem copies symlinks (such as `.fcpcache -> .`) as links.
        try FileManager.default.copyItem(
          at: template.appendingPathComponent(entry),
          to: library.appendingPathComponent(entry)
        )
      }
      return library
    }

    /// Opens `library` in Final Cut Pro, waits for it, then imports `fcpxml`
    /// and waits for `project` to appear in `event` of that library.
    internal static func importIntoLibrary(
      _ library: URL,
      fcpxml: URL,
      project: String,
      event: String,
      timeout: TimeInterval
    ) async throws {
      let libraryName = library.deletingPathExtension().lastPathComponent
      _ = try await ensureFinalCutReady()
      try runOpenTool(["-b", FCPApplication.bundleIdentifier, library.path])
      print("Opening library \(libraryName) in Final Cut Pro…")
      try await waitUntil(timeout: timeout, failure: .libraryOpenTimedOut(libraryName)) {
        openLibraryNames()?.contains(libraryName) == true
      }
      try openInFinalCut(fcpxml)
      print("Sent \(fcpxml.lastPathComponent) to Final Cut Pro; waiting for \(project)…")
      var warned = false
      try await waitUntil(timeout: timeout, failure: .importTimedOut(project)) {
        if let message = rejectionAlertText(warned: &warned) {
          dismissRejectionAlert()
          throw FCPXMLDSLCommandError.importRejected(message)
        }
        return projects(inLibrary: libraryName).contains("\(event)\t\(project)")
      }
      print("Import verified: \(project) in event \(event) of library \(libraryName).")
    }

    private static func waitUntil(
      timeout: TimeInterval,
      failure: FCPXMLDSLCommandError,
      _ condition: () throws -> Bool
    ) async throws {
      let deadline = Date().addingTimeInterval(timeout)
      while Date() < deadline {
        if try condition() {
          return
        }
        try await Task.sleep(nanoseconds: 1_000_000_000)
      }
      throw failure
    }

    private static func openLibraryNames() -> [String]? {
      let script = """
        set out to ""
        tell application id "\(FCPApplication.bundleIdentifier)"
          repeat with lib in libraries
            set out to out & (name of lib) & linefeed
          end repeat
        end tell
        return out
        """
      let result = runOSAScript(script)
      guard result.status == 0 else {
        return nil
      }
      return result.output.split(separator: "\n").map(String.init)
    }

    /// `event<TAB>project` lines for every project in the named library.
    private static func projects(inLibrary name: String) -> [String] {
      let quoted = name.replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: "\"", with: "\\\"")
      let script = """
        set out to ""
        tell application id "\(FCPApplication.bundleIdentifier)"
          repeat with ev in events of library "\(quoted)"
            repeat with proj in projects of ev
              set out to out & (name of ev) & tab & (name of proj) & linefeed
            end repeat
          end repeat
        end tell
        return out
        """
      let result = runOSAScript(script)
      guard result.status == 0 else {
        return []
      }
      return result.output.split(separator: "\n").map(String.init)
    }
  #endif
}
