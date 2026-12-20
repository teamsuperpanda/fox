import Foundation
import SwiftUI
import WidgetKit

struct FoxWidgetLabels: Codable {
  let quickCapture: String?
  let newNote: String?
  let recentNotes: String?
  let noNotes: String?
  let untitledNote: String?
  let hiddenTitles: String?
}

struct FoxWidgetNote: Codable, Identifiable {
  let id: String
  let title: String?
  let preview: String?
  let pinned: Bool?
  let color: String?
}

struct FoxWidgetSnapshot: Codable {
  let version: Int
  let generatedAt: Int?
  let accent: String?
  let redacted: Bool?
  let labels: FoxWidgetLabels?
  let notes: [FoxWidgetNote]?
}

enum FoxWidgetData {
  static let appGroup = "group.com.teamsuperpanda.fox"
  static let snapshotKey = "snapshot"
  static let snapshotVersion = 1
  static let fallbackAccent = "#8B9A6B"

  static func load() -> FoxWidgetSnapshot? {
    guard
      let defaults = UserDefaults(suiteName: appGroup),
      let raw = defaults.string(forKey: snapshotKey),
      let data = raw.data(using: .utf8),
      let snapshot = try? JSONDecoder().decode(FoxWidgetSnapshot.self, from: data),
      snapshot.version == snapshotVersion
    else {
      return nil
    }
    return snapshot
  }
}

extension FoxWidgetSnapshot {
  var accentColor: Color {
    Color(hex: accent ?? FoxWidgetData.fallbackAccent) ?? Color.accentColor
  }

  var isRedacted: Bool {
    redacted ?? false
  }

  var visibleNotes: [FoxWidgetNote] {
    guard !isRedacted else { return [] }
    return Array((notes ?? []).prefix(4))
  }

  func noteLink(_ id: String) -> URL? {
    let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
    return URL(string: "fox://note/\(encoded)")
  }

  func title(for note: FoxWidgetNote) -> String {
    let raw = note.title ?? ""
    if !raw.isEmpty { return raw }
    let untitled = labels?.untitledNote ?? ""
    return untitled.isEmpty ? note.id : untitled
  }

  var quickAddLabel: String {
    let quick = labels?.quickCapture ?? ""
    if !quick.isEmpty { return quick }
    let newNote = labels?.newNote ?? ""
    return newNote.isEmpty ? "Fox List" : newNote
  }
}

extension Color {
  init?(hex: String) {
    var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    if value.hasPrefix("#") {
      value.removeFirst()
    }
    guard value.count == 6, let rgb = UInt32(value, radix: 16) else { return nil }
    let red = Double((rgb & 0xFF0000) >> 16) / 255.0
    let green = Double((rgb & 0x00FF00) >> 8) / 255.0
    let blue = Double(rgb & 0x0000FF) / 255.0
    self.init(red: red, green: green, blue: blue)
  }
}

struct FoxWidgetEntry: TimelineEntry {
  let date: Date
  let snapshot: FoxWidgetSnapshot?
}

struct FoxWidgetProvider: TimelineProvider {
  func placeholder(in context: Context) -> FoxWidgetEntry {
    FoxWidgetEntry(date: Date(), snapshot: nil)
  }

  func getSnapshot(
    in context: Context,
    completion: @escaping (FoxWidgetEntry) -> Void
  ) {
    completion(FoxWidgetEntry(date: Date(), snapshot: FoxWidgetData.load()))
  }

  func getTimeline(
    in context: Context,
    completion: @escaping (Timeline<FoxWidgetEntry>) -> Void
  ) {
    let entry = FoxWidgetEntry(date: Date(), snapshot: FoxWidgetData.load())
    completion(Timeline(entries: [entry], policy: .never))
  }
}

extension View {
  @ViewBuilder
  func foxWidgetBackground(_ color: Color) -> some View {
    if #available(iOS 17.0, *) {
      self.containerBackground(for: .widget) { color }
    } else {
      self.background(color)
    }
  }
}
