import SwiftUI
import WidgetKit

@main
struct FoxWidgetBundle: WidgetBundle {
  @WidgetBundleBuilder
  var body: some Widget {
    widgets()
  }

  private func widgets() -> some Widget {
    if #available(iOSApplicationExtension 16.0, *) {
      return WidgetBundleBuilder.buildBlock(
        FoxQuickAddWidget(),
        FoxRecentNotesWidget(),
        FoxLockScreenWidget()
      )
    } else {
      return WidgetBundleBuilder.buildBlock(
        FoxQuickAddWidget(),
        FoxRecentNotesWidget()
      )
    }
  }
}
