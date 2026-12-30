import 'package:flutter/widgets.dart';

/// Web fallback for [ImageStore]: no writable documents directory, so
/// attachments are unavailable. Keep signatures in sync with `image_store_io.dart`.
class ImageStore {
  ImageStore({
    // Params mirror the IO store; unused on the web.
    // ignore: avoid_unused_constructor_parameters
    String? rootPath,
  });

  static const attachmentsDirectory = 'attachments';

  bool get isSupported => false;

  bool get isReady => false;

  Future<void> init() => Future<void>.value();

  Future<String> save(String sourcePath) async {
    throw UnsupportedError('Image attachments are not available on the web');
  }

  ImageProvider? imageProvider(String relativePath) => null;

  Future<void> commitPending(Set<String> referenced) => Future<void>.value();

  Future<Map<String, List<int>>> readAttachments(
    Iterable<String> relativePaths,
  ) async =>
      <String, List<int>>{};

  Future<void> restoreAttachment(String relativePath, List<int> bytes) =>
      Future<void>.value();

  Future<({int bytes, int count})> usage() async => (bytes: 0, count: 0);

  Future<void> sweep(Set<String> referenced) => Future<void>.value();

  Future<void> deleteUnreferenced(
    Iterable<String> candidates, {
    Iterable<String> stillReferenced = const [],
  }) =>
      Future<void>.value();
}
