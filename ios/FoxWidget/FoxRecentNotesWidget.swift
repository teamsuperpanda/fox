import SwiftUI
import WidgetKit

struct FoxRecentNotesWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(
      kind: "FoxRecentNotesWidget",
      provider: FoxWidgetProvider()
    ) { entry in
      FoxRecentNotesView(entry: entry)
    }
    .configurationDisplayName("Fox List")
    .supportedFamilies([.systemMedium])
  }
}

private struct FoxRecentNotesView: View {
  let entry: FoxWidgetEntry

  private var snapshot: FoxWidgetSnapshot? { entry.snapshot }

  private var labels: FoxWidgetLabels? { entry.snapshot?.labels }

  private var accent: Color {
    entry.snapshot?.accentColor ?? Color.accentColor
  }

  private var recentTitle: String {
    let text = labels?.recentNotes ?? ""
    return text.isEmpty ? "Fox List" : text
  }

  private var quickAddLabel: String {
    guard let snapshot = entry.snapshot else { return "Fox List" }
    return snapshot.quickAddLabel
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      header
      content
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .foxWidgetBackground(Color(UIColor.systemBackground))
  }

  private var header: some View {
    HStack(spacing: 8) {
      Text(recentTitle)
        .font(.headline)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
      Spacer(minLength: 4)
      Link(destination: URL(string: "fox://new")!) {
        Image(systemName: "plus.circle.fill")
          .font(.system(size: 22))
          .foregroundColor(accent)
          .frame(width: 44, height: 44)
      }
      .accessibilityLabel(Text(quickAddLabel))
    }
  }

  @ViewBuilder
  private var content: some View {
    if let loaded = snapshot, loaded.isRedacted {
      Text(labels?.hiddenTitles ?? "")
        .font(.subheadline)
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    } else if let notes = snapshot?.visibleNotes, !notes.isEmpty {
      VStack(alignment: .leading, spacing: 2) {
        ForEach(notes) { note in
          rowLink(for: note)
        }
        Spacer(minLength: 0)
      }
    } else {
      Text(labels?.noNotes ?? "")
        .font(.subheadline)
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
  }

  @ViewBuilder
  private func rowLink(for note: FoxWidgetNote) -> some View {
    if let url = snapshot?.noteLink(note.id) {
      Link(destination: url) {
        noteRow(note)
      }
    } else {
      noteRow(note)
    }
  }

  private func noteRow(_ note: FoxWidgetNote) -> some View {
    let title = snapshot?.title(for: note) ?? note.id
    let preview = note.preview ?? ""
    let barColor = note.color.flatMap { Color(hex: $0) }
    return HStack(alignment: .center, spacing: 8) {
      if let barColor = barColor {
        RoundedRectangle(cornerRadius: 2)
          .fill(barColor)
          .frame(width: 3, height: 22)
      }
      VStack(alignment: .leading, spacing: 1) {
        Text(title)
          .font(.subheadline)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
          .foregroundColor(.primary)
        if !preview.isEmpty {
          Text(preview)
            .font(.caption)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundColor(.secondary)
        }
      }
      Spacer(minLength: 0)
    }
    .frame(minHeight: 36)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}
