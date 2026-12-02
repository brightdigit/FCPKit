//
//  Layout+Anchors.swift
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

extension Layout {
  /// Shortens anchored items that ran to the host's end so they still end at
  /// the host's end once transition packing trims the host.
  ///
  /// The DSL default (a title inheriting its host's duration) authors anchors
  /// that span the whole clip. Packing removes `T/2` per adjacent transition
  /// from the host; without this, neighbouring hosts' titles overlap in their
  /// lane by those handles and Final Cut Pro bumps or merges them.
  internal static func trimmingAnchorsToHostEnd(
    _ items: [FCPKit.AnchoredItem]?,
    _ placement: Placement,
    _ overlap: Overlap,
    _ tickDenominator: Int32
  ) -> [FCPKit.AnchoredItem]? {
    trimmingAnchorsToHostEnd(
      items,
      authored: placement.start + placement.duration + overlap.next,
      packed: placement.duration,
      tickDenominator: tickDenominator
    )
  }

  private static func trimmingAnchorsToHostEnd(
    _ items: [FCPKit.AnchoredItem]?,
    authored: Int64,
    packed: Int64,
    tickDenominator: Int32
  ) -> [FCPKit.AnchoredItem]? {
    guard authored != packed else {
      return items
    }
    return items?.map { item in
      mapTiming(item) { offset, duration in
        guard
          let start = try? ticks(offset ?? "0s", tickDenominator, "anchor"),
          let length = try? ticks(duration, tickDenominator, "anchor"),
          start + length == authored, start < packed
        else {
          return (offset, duration)
        }
        return (offset, render(packed - start, tickDenominator))
      }
    }
  }

  /// Rebases anchored offsets onto each spine host's media `start`.
  ///
  /// The DSL authors anchor offsets relative to the host's visible head, but
  /// FCPXML measures an anchored item's `offset` in its parent's local time,
  /// which begins at the parent's `start`. Run after every pass that sets a
  /// host's final `start` (transition handles, still origin).
  internal static func basingAnchorsOnHostStarts(
    _ items: [FCPKit.SpineItem]
  ) -> [FCPKit.SpineItem] {
    items.map { item in
      switch item {
      case .assetClip(var clip):
        clip.anchoredItems = shifting(clip.anchoredItems, by: clip.start)
        return .assetClip(clip)
      case .video(var video):
        video.anchoredItems = shifting(video.anchoredItems, by: video.start)
        return .video(video)
      default:
        return item
      }
    }
  }

  private static func shifting(
    _ items: [FCPKit.AnchoredItem]?,
    by start: String?
  ) -> [FCPKit.AnchoredItem]? {
    guard let start, let origin = FCPTime(start), origin.numerator != 0 else {
      return items
    }
    return items?.map { item in
      mapTiming(item) { offset, duration in
        let local = FCPTime(offset ?? "0s") ?? FCPTime(numerator: 0)
        let based = (try? origin.adding(local))?.description ?? offset
        return (based, duration)
      }
    }
  }

  private static func mapTiming(
    _ item: FCPKit.AnchoredItem,
    _ transform: (String?, String?) -> (String?, String?)
  ) -> FCPKit.AnchoredItem {
    switch item {
    case .title(var title):
      (title.offset, title.duration) = transform(title.offset, title.duration)
      return .title(title)
    case .assetClip(var clip):
      (clip.offset, clip.duration) = transform(clip.offset, clip.duration)
      return .assetClip(clip)
    case .video(var video):
      (video.offset, video.duration) = transform(video.offset, video.duration)
      return .video(video)
    case .generator(var gen):
      (gen.offset, gen.duration) = transform(gen.offset, gen.duration)
      return .generator(gen)
    default:
      return item
    }
  }
}
