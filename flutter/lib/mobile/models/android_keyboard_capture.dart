import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';

/// Owned by one Android remote page. Capture is window-wide, while the
/// Command/Option preference belongs to the Mac being controlled.
class AndroidKeyboardCapture with WidgetsBindingObserver {
  static const _swapKey = 'android-swap-command-option';
  final FFI ffi;
  final FocusNode focus;
  final bool supported;
  late final enabled = supported.obs;
  late final swap =
      (bind.mainGetPeerFlutterOptionSync(id: ffi.id, k: _swapKey) == 'Y').obs;
  late final Worker _waiting;
  bool _active = false;
  bool _capturing = false;
  bool _tabDown = false;
  bool _ended = false;
  bool _guideReady = false;

  AndroidKeyboardCapture(this.ffi, this.focus, {required this.supported}) {
    focus.addListener(_sync);
    ffi.ffiModel.addListener(_sync);
    ffi.ffiModel.onKeyboardCaptureEnd = disable;
    _waiting = ever(ffi.ffiModel.waitForFirstImage, (_) => _sync());
    WidgetsBinding.instance.addObserver(this);
    if (!supported) unawaited(_refreshShortcutService());
    _sync();
  }

  Future<void> _refreshShortcutService() async {
    final connected = await ffi.invokeMethod('shortcut_service_enabled');
    if (_ended) return;
    enabled.value = connected;
    _sync();
  }

  void toggle() {
    enabled.toggle();
    if (enabled.value) focus.requestFocus();
    _sync();
  }

  void toggleSwap({bool requestFocus = true}) {
    if (ffi.ffiModel.pi.platform != kPeerPlatformMacOS) return;
    _release();
    swap.toggle();
    unawaited(bind.sessionSetFlutterOption(
        sessionId: ffi.sessionId, k: _swapKey, v: swap.value ? 'Y' : ''));
    if (requestFocus) focus.requestFocus();
    _sync();
  }

  void disable() {
    if (_ended) return;
    _ended = true;
    if (!supported) unawaited(ffi.invokeMethod('set_shortcut_guide'));
    enabled.value = false;
    _setActive(false, false);
  }

  void dispose() {
    disable();
    focus.removeListener(_sync);
    ffi.ffiModel.removeListener(_sync);
    ffi.ffiModel.onKeyboardCaptureEnd = null;
    _waiting.dispose();
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!supported && !_ended && state == AppLifecycleState.resumed) {
      unawaited(_refreshShortcutService());
    }
    _sync();
  }

  void _sync() {
    if (_ended) return;
    final model = ffi.ffiModel;
    final mac = model.pi.platform == kPeerPlatformMacOS;
    final ready = focus.hasPrimaryFocus &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        !ffi.closed &&
        ffi.connType == ConnType.defaultConn &&
        model.pi.isSet.value &&
        !model.waitForFirstImage.value &&
        model.keyboard &&
        !model.viewOnly &&
        (mac || model.isPeerWindows);
    if (!supported && ready != _guideReady) {
      _guideReady = ready;
      unawaited(ffi.invokeMethod('set_shortcut_guide', ready));
    }
    _setActive(ready && (enabled.value || (mac && swap.value)),
        ready && enabled.value);
  }

  void _setActive(bool active, bool capture) {
    if (_active != active) {
      _active = active;
      if (active) {
        FocusManager.instance.addEarlyKeyEventHandler(_handle);
      } else {
        FocusManager.instance.removeEarlyKeyEventHandler(_handle);
        _release();
      }
    }
    if (_capturing == capture) return;
    _capturing = capture;
    unawaited(ffi.invokeMethod('set_keyboard_capture', capture).then((ok) {
      if (!ok && capture && _capturing) {
        enabled.value = false;
        _sync();
      }
    }));
  }

  void _release() {
    final input = ffi.inputModel;
    // Replay the keys actually sent, even after view-only takes effect.
    if (_tabDown) {
      input.newKeyboardMode(
          '', PhysicalKeyboardKey.tab.usbHidUsage & 0xffff, false, false);
    }
    _tabDown = false;
    input.toReleaseKeys.release((up) {
      input.handleKeyUpEventModifiers(up);
      input.newKeyboardMode(
          '', up.physicalKey.usbHidUsage & 0xffff, false, false);
      return KeyEventResult.handled;
    });
  }

  // Rust applies its existing Ctrl/Command preference after this swap.
  static final _swapped = {
    PhysicalKeyboardKey.altLeft: (
      PhysicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.metaLeft
    ),
    PhysicalKeyboardKey.altRight: (
      PhysicalKeyboardKey.metaRight,
      LogicalKeyboardKey.metaRight
    ),
    PhysicalKeyboardKey.metaLeft: (
      PhysicalKeyboardKey.altLeft,
      LogicalKeyboardKey.altLeft
    ),
    PhysicalKeyboardKey.metaRight: (
      PhysicalKeyboardKey.altRight,
      LogicalKeyboardKey.altRight
    ),
  };

  KeyEventResult _handle(KeyEvent event) {
    if (event.physicalKey == PhysicalKeyboardKey.tab) {
      _tabDown = event is! KeyUpEvent;
    }
    if (ffi.ffiModel.pi.platform != kPeerPlatformMacOS) {
      return KeyEventResult.ignored;
    }
    final mapped = _swapped[event.physicalKey];
    if (mapped == null) return KeyEventResult.ignored;
    if (event is KeyUpEvent) {
      // A settings change may have already released this physical key.
      final held = ffi.inputModel.toReleaseKeys;
      final key = swap.value ? mapped.$1 : event.physicalKey;
      if (![
        held.lastLAltKeyEvent,
        held.lastRAltKeyEvent,
        held.lastLCommandKeyEvent,
        held.lastRCommandKeyEvent
      ].any((up) => up?.physicalKey == key)) return KeyEventResult.handled;
    }
    if (!swap.value) return KeyEventResult.ignored;
    if (event is! KeyRepeatEvent) {
      final create = event is KeyUpEvent ? KeyUpEvent.new : KeyDownEvent.new;
      ffi.inputModel.handleKeyEvent(create(
          physicalKey: mapped.$1,
          logicalKey: mapped.$2,
          timeStamp: event.timeStamp));
    }
    return KeyEventResult.handled;
  }
}
