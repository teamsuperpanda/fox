import UIKit

/// Saves shared text and URLs into the shared App Group container, then asks
/// Fox List to open. If opening the app is refused, the next launch imports it.
final class ShareViewController: UIViewController {
  private static let appGroup = "group.com.teamsuperpanda.fox"
  private static let pendingFileName = "pending-share.json"
  private static let plainTextType = "public.plain-text"
  private static let textType = "public.text"
  private static let urlType = "public.url"

  private let spinner = UIActivityIndicatorView(style: .medium)

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    spinner.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(spinner)
    NSLayoutConstraint.activate([
      spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])
    spinner.startAnimating()
    collectSharedItems()
  }

  private func collectSharedItems() {
    let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
    let providers = items.flatMap { $0.attachments ?? [] }
    guard !providers.isEmpty else {
      finish(with: fallbackText(from: items))
      return
    }

    var results = [String?](repeating: nil, count: providers.count)
    let lock = NSLock()
    let group = DispatchGroup()
    for (index, provider) in providers.enumerated() {
      if provider.hasItemConformingToTypeIdentifier(Self.plainTextType) {
        group.enter()
        _ = provider.loadItem(
          forTypeIdentifier: Self.plainTextType,
          options: nil
        ) { item, _ in
          let text = Self.string(from: item)
          lock.lock()
          results[index] = text
          lock.unlock()
          group.leave()
        }
      } else if provider.hasItemConformingToTypeIdentifier(Self.textType) {
        group.enter()
        _ = provider.loadItem(
          forTypeIdentifier: Self.textType,
          options: nil
        ) { item, _ in
          let text = Self.string(from: item)
          lock.lock()
          results[index] = text
          lock.unlock()
          group.leave()
        }
      } else if provider.hasItemConformingToTypeIdentifier(Self.urlType) {
        group.enter()
        _ = provider.loadItem(
          forTypeIdentifier: Self.urlType,
          options: nil
        ) { item, _ in
          let url = Self.string(from: item)
          lock.lock()
          results[index] = url
          lock.unlock()
          group.leave()
        }
      }
    }
    group.notify(queue: .main) { [weak self] in
      guard let self = self else { return }
      let shared = results.compactMap { $0 }
      self.finish(with: shared.isEmpty ? self.fallbackText(from: items) : shared)
    }
  }

  private static func string(from item: NSSecureCoding?) -> String? {
    switch item {
    case let value as String:
      return value
    case let value as NSString:
      return value as String
    case let value as NSAttributedString:
      return value.string
    case let value as URL:
      return value.absoluteString
    case let value as NSURL:
      guard let absolute = value.absoluteString else { return nil }
      return absolute
    default:
      return nil
    }
  }

  private func fallbackText(from items: [NSExtensionItem]) -> [String] {
    var texts: [String] = []
    for item in items {
      if let content = item.attributedContentText?.string, !content.isEmpty {
        texts.append(content)
      } else if let title = item.attributedTitle?.string, !title.isEmpty {
        texts.append(title)
      }
    }
    return texts
  }

  private func finish(with rawItems: [String]) {
    let items = rawItems
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
    guard !items.isEmpty, let url = pendingURL() else {
      cancel()
      return
    }
    do {
      let pending = Self.pendingItems(at: url) + items
      let data = try JSONSerialization.data(withJSONObject: pending, options: [])
      try data.write(to: url, options: .atomic)
    } catch {
      cancel()
      return
    }
    openContainingApp()
  }

  /// Items left by an earlier share that Fox List has not drained yet. A missing or
  /// unreadable file counts as empty so one bad write cannot block a new share.
  private static func pendingItems(at url: URL) -> [String] {
    guard
      let data = try? Data(contentsOf: url),
      let items = try? JSONDecoder().decode([String].self, from: data)
    else {
      return []
    }
    return items
  }

  private func pendingURL() -> URL? {
    guard
      let container = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: Self.appGroup
      )
    else {
      return nil
    }
    let directory = container.appendingPathComponent(
      "Library/Caches",
      isDirectory: true
    )
    do {
      try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
      )
    } catch {
      return nil
    }
    return directory.appendingPathComponent(Self.pendingFileName)
  }

  private func openContainingApp() {
    let complete: () -> Void = { [weak self] in
      self?.extensionContext?.completeRequest(
        returningItems: [],
        completionHandler: nil
      )
    }
    guard let foxURL = URL(string: "fox://share") else {
      complete()
      return
    }
    extensionContext?.open(foxURL) { _ in complete() }
  }

  private func cancel() {
    let error = NSError(
      domain: "com.teamsuperpanda.fox.ShareExtension",
      code: 1,
      userInfo: nil
    )
    extensionContext?.cancelRequest(withError: error)
  }
}
