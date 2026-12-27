import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/mobile/pages/remote_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';

class _Binding extends Fake implements RustdeskImpl {
  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;
  final keys = <String>[];
  bool swap = false;

  @override
  bool sessionGetToggleOptionSync(
          {required SessionID sessionId, required String arg, dynamic hint}) =>
      arg == 'allow_swap_key' && swap;

  @override
  Future<void> sessionInputKey(
      {required SessionID sessionId,
      required String name,
      required bool down,
      required bool press,
      required bool alt,
      required bool ctrl,
      required bool shift,
      required bool command,
      dynamic hint}) async {
    final action = press
        ? 'press'
        : down
            ? 'down'
            : 'up';
    final modifiers = [
      if (command) 'Cmd',
      if (ctrl) 'Ctrl',
      if (alt) 'Alt',
      if (shift) 'Shift'
    ];
    keys.add('$action ${[...modifiers, name].join('+')}');
  }

  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';
  @override
  String getLocalFlutterOption({required String k, dynamic hint}) => '';
  @override
  bool isDisableAb({dynamic hint}) => false;
  @override
  bool isDisableAccount({dynamic hint}) => false;
  @override
  bool isDisableGroupPanel({dynamic hint}) => false;
}

void main() {
  final binding = _Binding();
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    isTest = true;
    platformFFI.setBindingForTesting(binding);
    await initGlobalFFI();
  });

  setUp(() {
    binding.keys.clear();
    binding.swap = false;
    gFFI.ffiModel.pi
      ..platform = kPeerPlatformMacOS
      ..isSet.value = true;
    gFFI.ffiModel.waitForFirstImage.value = false;
  });

  test('Mac switch ends with Command up, including Ctrl/Command swap',
      () async {
    await switchRemoteApp(gFFI);
    binding.swap = true;
    await switchRemoteApp(gFFI);
    expect(binding.keys, [
      'down Cmd+Meta',
      'press Cmd+VK_TAB',
      'up Cmd+Meta',
      'down Ctrl+VK_CONTROL',
      'press Ctrl+VK_TAB',
      'up Ctrl+VK_CONTROL'
    ]);
  });

  testWidgets(
      'held modifiers allow repeated reverse Tab without a synthetic release',
      (tester) async {
    for (final key in [
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.metaRight,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.altRight
    ]) {
      final mac = key == LogicalKeyboardKey.metaLeft ||
          key == LogicalKeyboardKey.metaRight;
      gFFI.ffiModel.pi.platform =
          mac ? kPeerPlatformMacOS : kPeerPlatformWindows;
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftRight);
      await switchRemoteApp(gFFI);
      await switchRemoteApp(gFFI);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftRight);
      await tester.sendKeyUpEvent(key);
      expect(binding.keys,
          List.filled(2, 'press ${mac ? "Cmd" : "Alt"}+Shift+VK_TAB'));
      binding.keys.clear();
    }
    await switchRemoteApp(gFFI);
    expect(binding.keys, ['press Alt+VK_TAB']);
  });
}
