import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/services/haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('lightHaptic', () {
    test('fires a selection click when enabled', () async {
      lightHaptic(enabled: true);
      await Future<void>.delayed(Duration.zero);

      expect(
        calls.where((call) => call.method == 'HapticFeedback.vibrate'),
        hasLength(1),
      );
    });

    test('does nothing when disabled', () async {
      lightHaptic(enabled: false);
      await Future<void>.delayed(Duration.zero);

      expect(
        calls.where((call) => call.method == 'HapticFeedback.vibrate'),
        isEmpty,
      );
    });
  });
}
