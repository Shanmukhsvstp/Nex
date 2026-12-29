import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex/pc/background.dart';
import 'package:nex/pc/session.dart';

class TestConnection extends PcSession {
  bool connected = false;
  bool live = false;
  @override
  bool get paired => connected;
  @override
  bool get handsFreeActive => live;
  void change(bool paired, bool streaming) {
    connected = paired;
    live = streaming;
    notifyListeners();
  }

  @override
  void stopMic() => change(connected, false);
  @override
  void disconnect() => change(false, false);
}

void main() {
  testWidgets(
    'one Android service follows pairing, hands free, mute and disconnect',
    (tester) async {
      final pc = TestConnection();
      final background = CompanionBackground(pc);
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      const channel = CompanionBackground.channel;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      Future<void> action(String method) async {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method)),
          (_) {},
        );
        await tester.pump();
      }

      background.attach();
      pc.change(true, false);
      pc.change(true, true);
      pc.change(true, true);
      expect(background.streaming, isTrue);
      await action('mute');
      expect(background.streaming, isFalse);
      expect(pc.paired, isTrue);
      await action('disconnect');
      expect(pc.paired, isFalse);
      expect(calls, ['chat', 'live', 'chat', 'off']);
      background.dispose();
      pc.dispose();
      messenger.setMockMethodCallHandler(channel, null);
    },
  );
}
