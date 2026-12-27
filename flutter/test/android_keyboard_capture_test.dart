import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/common.dart' show SessionID;
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/mobile/models/android_keyboard_capture.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

class _Session extends Fake implements FFI {
  @override
  final SessionID sessionId = const Uuid().v4obj();
  @override
  String id = 'mac';
  @override
  bool closed = false;
  @override
  ConnType connType = ConnType.defaultConn;
  @override
  late final ffiModel = FfiModel(WeakReference<FFI>(this));
  @override
  late final _Input inputModel = _Input(WeakReference<FFI>(this));
  final captures = <bool>[];
  final guide = <bool?>[];
  bool shortcutService = false;

  @override
  Future<bool> invokeMethod(String method, [dynamic arguments]) async {
    if (method == 'set_shortcut_guide') {
      guide.add(arguments);
      return true;
    }
    if (method == 'shortcut_service_enabled') return shortcutService;
    if (method != 'set_keyboard_capture') throw UnimplementedError(method);
    captures.add(arguments);
    return true;
  }
}

class _Input extends InputModel {
  _Input(super.parent);
  final sent = <int>[];

  @override
  KeyEventResult handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) handleKeyDownEventModifiers(event);
    if (event is KeyUpEvent) handleKeyUpEventModifiers(event);
    newKeyboardMode('', event.physicalKey.usbHidUsage & 0xffff,
        event is! KeyUpEvent, false);
    return KeyEventResult.handled;
  }

  @override
  void newKeyboardMode(
      String character, int usbHid, bool down, bool iosCapsLock) {
    sent.add(down ? usbHid : -usbHid);
  }
}

class _Binding extends Fake implements RustdeskImpl {
  final _Session session;
  _Binding(this.session);
  final settings = <(String, String), String>{};

  @override
  String mainGetPeerFlutterOptionSync(
          {required String id, required String k, dynamic hint}) =>
      settings[(id, k)] ?? '';

  @override
  Future<void> sessionSetFlutterOption(
      {required SessionID sessionId,
      required String k,
      required String v,
      dynamic hint}) async {
    expect(sessionId, session.sessionId);
    settings[(session.id, k)] = v;
  }
}

void main() {
  testWidgets('legacy shortcut guide follows a focused controllable desktop',
      (t) async {
    final session = _Session();
    platformFFI.setBindingForTesting(_Binding(session));
    final model = session.ffiModel;
    model.pi
      ..platform = kPeerPlatformWindows
      ..isSet.value = true;
    model.setPermissions({'keyboard': false});
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final focus = FocusNode();
    await t.pumpWidget(Focus(
        focusNode: focus, autofocus: true, child: const SizedBox()));
    await t.pump();
    final capture = AndroidKeyboardCapture(session, focus, supported: false);
    await t.pump();
    expect(session.guide, isEmpty);
    model.waitForFirstImage.value = false;
    await t.pump();
    expect(session.guide, isEmpty);
    model.setPermissions({'keyboard': true});
    model.waitForFirstImage.value = true;
    await t.pump();
    expect(session.guide, isEmpty);
    model.waitForFirstImage.value = false;
    await t.pump();
    expect(session.guide, [true]);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(session.guide.last, false);
    session.shortcutService = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(session.captures.last, true);
    capture.dispose();
    expect(session.guide.last, isNull);
    focus.dispose();
  });

  testWidgets('Android Mac modifier mapping follows the peer, not the Tab key',
      (t) async {
    final session = _Session();
    platformFFI.setBindingForTesting(_Binding(session));
    session.ffiModel.pi
      ..platform = kPeerPlatformMacOS
      ..isSet.value = true;
    session.ffiModel.waitForFirstImage.value = false;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final focus = FocusNode();
    final input = session.inputModel;
    await t.pumpWidget(Focus(
        focusNode: focus,
        autofocus: true,
        onKeyEvent: (_, e) => input.handleKeyEvent(e),
        child: const SizedBox()));
    await t.pump();
    var capture = AndroidKeyboardCapture(session, focus, supported: true);
    expect(session.captures, [true]);
    expect(session.guide, isEmpty);

    Future<void> chord(LogicalKeyboardKey key, int hid) async {
      input.sent.clear();
      await t.sendKeyDownEvent(key);
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyC);
      await t.sendKeyUpEvent(key);
      expect(input.sent, [hid, 225, 43, -43, 43, -43, -225, 6, -6, -hid]);
    }

    await chord(LogicalKeyboardKey.altLeft, 226);
    await chord(LogicalKeyboardKey.metaRight, 231);
    capture.toggleSwap();
    await chord(LogicalKeyboardKey.altLeft, 227);
    await chord(LogicalKeyboardKey.altRight, 231);
    await chord(LogicalKeyboardKey.metaLeft, 226);
    await chord(LogicalKeyboardKey.metaRight, 230);
    await chord(LogicalKeyboardKey.controlLeft, 224);
    input.sent.clear();
    await t.sendKeyDownEvent(LogicalKeyboardKey.altRight);
    focus.unfocus();
    await t.pump();
    expect(input.sent, [231, -231]);
    expect(session.captures.last, false);
    await t.sendKeyUpEvent(LogicalKeyboardKey.altRight);
    capture.dispose();
    focus.requestFocus();
    await t.pump();
    capture = AndroidKeyboardCapture(session, focus, supported: false);
    await chord(LogicalKeyboardKey.altLeft, 227);
    expect(session.captures.last, false);
    // Returning from Accessibility Settings activates legacy capture only
    // while a controllable remote desktop is focused.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    session.shortcutService = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(session.captures.last, true);
    await chord(LogicalKeyboardKey.altLeft, 227);
    input.sent.clear();
    await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await t.sendKeyDownEvent(LogicalKeyboardKey.tab);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(session.captures.last, false);
    expect(input.sent, [227, 43, -43, -227]);
    await t.sendKeyUpEvent(LogicalKeyboardKey.tab);
    await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    session.shortcutService = false;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(session.captures.last, false);
    session.ffiModel.pi.platform = kPeerPlatformWindows;
    await chord(LogicalKeyboardKey.altLeft, 226);
    capture.dispose();
    session.id = 'other';
    session.ffiModel.pi.platform = kPeerPlatformMacOS;
    capture = AndroidKeyboardCapture(session, focus, supported: true);
    await chord(LogicalKeyboardKey.altLeft, 226);
    capture.dispose();
    focus.dispose();
  });
}
