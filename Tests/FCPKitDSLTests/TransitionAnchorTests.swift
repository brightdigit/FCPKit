//
//  TransitionAnchorTests.swift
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

import FCPKit
import FCPKitDSL
import Foundation
import Testing

/// Anchored titles must stay on their hosts once transition packing gives
/// the hosts a media `start` and trims their durations.
@Suite
internal struct TransitionAnchorTests {
  private struct Cut: Document {
    var body: some DocumentContent {
      Sequence(format: .p1080p24) {
        Color.white.duration(2.0).anchor(lane: 1) { Title("One") }
        Transition(.crossDissolve)
        Color.green.duration(5.0).anchor(lane: 1) { Title("Two") }
        Transition(.push)
        AssetClip(
          .still(url: URL(fileURLWithPath: "/tmp/Slide.png"), width: 1_920, height: 1_080)
        )
        .duration(4.0)
        .anchor(lane: 1) { Title("Three") }
      }
    }
  }

  private struct TitleMissing: Error {}

  private static func hosts() throws -> [FCPKit.Video] {
    try StoryItemSupport.spine(Cut().export()).compactMap { item in
      guard case .video(let video) = item else {
        return nil
      }
      return video
    }
  }

  private static func title(of host: FCPKit.Video) throws -> FCPKit.Title {
    guard case .title(let title) = try #require(host.anchoredItems?.first) else {
      throw TitleMissing()
    }
    return title
  }

  @Test
  internal func titleOffsetsStartAtTheirHostsMediaStart() throws {
    let hosts = try Self.hosts()
    #expect(hosts.count == 3)
    // FCPXML anchored offsets are in the parent's local time, which begins
    // at the parent's `start` (T/2 handles; 3600s origin for stills).
    let offsets = try hosts.map { try Self.title(of: $0).offset.flatMap(FCPTime.init)?.seconds }
    #expect(offsets == [0, 0.5, 3_600.5])
    let starts = hosts.map { $0.start.flatMap(FCPTime.init)?.seconds ?? 0 }
    #expect(starts == [0, 0.5, 3_600.5])
  }

  @Test
  internal func hostLengthTitlesShrinkWithTheirHosts() throws {
    let hosts = try Self.hosts()
    for host in hosts {
      let title = try Self.title(of: host)
      #expect(
        title.duration.flatMap(FCPTime.init)?.seconds
          == host.duration.flatMap(FCPTime.init)?.seconds)
    }
  }
}
