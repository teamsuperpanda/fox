import SwiftUI
import WidgetKit

struct FoxQuickAddWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(
      kind: "FoxQuickAddWidget",
      provider: FoxWidgetProvider()
    ) { entry in
      FoxQuickAddView(entry: entry)
    }
    .configurationDisplayName("Fox List")
    .supportedFamilies([.systemSmall])
  }
}

private struct FoxQuickAddView: View {
  let entry: FoxWidgetEntry

  private var accent: Color {
    entry.snapshot?.accentColor ?? Color.accentColor
  }

  private var label: String {
    guard let snapshot = entry.snapshot else { return "" }
    let quick = snapshot.labels?.quickCapture ?? ""
    if !quick.isEmpty { return quick }
    return snapshot.labels?.newNote ?? ""
  }

  private var accessibilityLabel: String {
    label.isEmpty ? "Fox List" : label
  }

  var body: some View {
    Link(destination: URL(string: "fox://new")!) {
      VStack(alignment: .leading, spacing: 8) {
        Image(systemName: "plus.circle.fill")
          .font(.system(size: 32))
          .foregroundColor(accent)
        if !label.isEmpty {
          Text(label)
            .font(.headline)
            .foregroundColor(.primary)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .padding(4)
      .contentShape(Rectangle())
    }
    .accessibilityLabel(Text(accessibilityLabel))
    .foxWidgetBackground(Color(UIColor.systemBackground))
  }
}
