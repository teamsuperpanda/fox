import 'package:app_links/app_links.dart';

/// Links the OS hands the app: Android intents, iOS Shortcuts and any other
/// app opening a `fox://` URL.
///
/// The platform plugins replay the launch link on this stream, so a cold start
/// needs no separate initial-link call and cannot open a note twice.
Stream<String> foxIncomingLinks() =>
    AppLinks().uriLinkStream.map((uri) => uri.toString());
