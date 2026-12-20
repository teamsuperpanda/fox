import SwiftUI
import WidgetKit

@available(iOSApplicationExtension 16.0, *)
struct FoxLockScreenWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(
      kind: "FoxLockScreenWidget",
      provider: FoxWidgetProvider()
    ) { entry in
      FoxLockScreenQuickAddView(entry: entry)
    }
    .configurationDisplayName("Fox List")
    .supportedFamilies([.accessoryCircular, .accessoryRectangular])
  }
}

@available(iOSApplicationExtension 16.0, *)
private struct FoxLockScreenQuickAddView: View {
  @Environment(\.widgetFamily) private var family
  let entry: FoxWidgetEntry

  private var label: String {
    guard let snapshot = entry.snapshot else { return "Fox List" }
    return snapshot.quickAddLabel
  }

  var body: some View {
    Link(destination: URL(string: "fox://new")!) {
      if family == .accessoryCircular {
        ZStack {
          AccessoryWidgetBackground()
          Image(systemName: "plus")
            .font(.system(size: 22, weight: .semibold))
        }
        .accessibilityLabel(Text(label))
      } else {
        HStack(spacing: 8) {
          Image(systemName: "plus.circle.fill")
          Text(label)
            .font(.headline)
            .lineLimit(1)
        }
        .accessibilityLabel(Text(label))
      }
    }
  }
}
