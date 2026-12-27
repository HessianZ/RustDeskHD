import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' show SessionID;
import 'package:flutter_hbb/main.dart' show kWindowId;
import 'package:flutter_hbb/common/widgets/gestures.dart';
import 'package:flutter_hbb/common/widgets/remote_input.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/android_scroll_momentum.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

class _Binding extends Fake implements RustdeskImpl {
  final sentMouse = <Map<String, dynamic>>[];
  final sentPointer = <Map<String, dynamic>>[];

  @override
  Future<void> sessionSendMouse(
      {required SessionID sessionId, required String msg, dynamic hint}) async {
    sentMouse.add(Map<String, dynamic>.from(json.decode(msg)));
  }

  @override
  Future<void> sessionSendPointer(
      {required SessionID sessionId, required String msg, dynamic hint}) async {
    sentPointer.add(Map<String, dynamic>.from(json.decode(msg)));
  }
}

class _PeerInfo extends Fake implements PeerInfo {
  @override
  String platform;

  _PeerInfo(this.platform);
}

class _FfiModel extends Fake implements FfiModel {
  @override
  final PeerInfo pi;

  _FfiModel({String platform = kPeerPlatformMacOS}) : pi = _PeerInfo(platform);

  @override
  bool get viewOnly => false;

  @override
  bool get showMyCursor => false;

  @override
  bool get touchMode => false;

  @override
  bool isAndroidLargeScreenMode = false;

  @override
  bool get effectiveTouchMode => isAndroidLargeScreenMode;

  @override
  bool get keyboard => true;

  @override
  bool get isPeerMobile => false;

  @override
  bool get isPeerAndroid => false;
}

class _CanvasModel extends Fake implements CanvasModel {
  int panXCalls = 0;
  int panYCalls = 0;
  int scaleCalls = 0;

  @override
  ScrollStyle get scrollStyle => ScrollStyle.scrollauto;

  @override
  bool get locked => false;

  @override
  void panX(double dx, [bool check = true]) {
    panXCalls++;
  }

  @override
  void panY(double dy, [bool check = true]) {
    panYCalls++;
  }

  @override
  void updateScale(double v, Offset focalPoint) {
    scaleCalls++;
  }
}

class _CursorModel extends Fake implements CursorModel {
  @override
  bool shouldBlock(double x, double y) => false;

  @override
  Future<bool> move(double x, double y) async => true;

  @override
  bool isInRemoteRect(Offset pos) => true;

  @override
  bool get lastIsBlocked => false;
}

class _Session extends Fake implements FFI {
  @override
  final SessionID sessionId = const Uuid().v4obj();

  @override
  final _FfiModel ffiModel;

  @override
  final _CanvasModel canvasModel = _CanvasModel();

  @override
  final _CursorModel cursorModel = _CursorModel();

  late InputModel _inputModel;

  @override
  InputModel get inputModel => _inputModel;

  @override
  ConnType get connType => ConnType.defaultConn;

  _Session({String platform = kPeerPlatformMacOS})
      : ffiModel = _FfiModel(platform: platform);
}

class _RecordingInputModel extends InputModel {
  _RecordingInputModel(WeakReference<FFI> parent, {bool android = false})
      : _momentum = android ? AndroidScrollMomentum() : null,
        super(parent);

  final AndroidScrollMomentum? _momentum;

  @override
  AndroidScrollMomentum? get androidScrollMomentum =>
      _momentum ?? super.androidScrollMomentum;

  final recorded = <(Map<String, dynamic>, Offset)>[];

  @override
  Map<String, dynamic>? handleMouse(
    Map<String, dynamic> evt,
    Offset offset, {
    bool onExit = false,
    bool moveCanvas = true,
    bool edgeScroll = false,
  }) {
    recorded.add((Map<String, dynamic>.from(evt), offset));
    return evt;
  }
}

final _sessions = <_Session>[];

_RecordingInputModel _createInput({String platform = kPeerPlatformMacOS}) {
  final session = _Session(platform: platform);
  _sessions.add(session);
  final input = _RecordingInputModel(WeakReference(session));
  session._inputModel = input;
  return input;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const multiWindowChannel = MethodChannel('mixin.one/flutter_multi_window_channel');
  int? previousWindowId;

  setUp(() {
    previousWindowId = kWindowId;
    kWindowId = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(multiWindowChannel, (_) async => '[]');
  });

  tearDown(() {
    kWindowId = previousWindowId;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(multiWindowChannel, null);
  });

  test('hover pointer kind gate allows touch only on Android and rejects unrelated kinds', () {
    expect(
      InputModel.shouldHandleHoverPointerKind(
        ui.PointerDeviceKind.mouse,
        isAndroidPlatform: true,
      ),
      isTrue,
    );
    expect(
      InputModel.shouldHandleHoverPointerKind(
        ui.PointerDeviceKind.touch,
        isAndroidPlatform: true,
      ),
      isTrue,
    );
    for (final kind in const [
      ui.PointerDeviceKind.stylus,
      ui.PointerDeviceKind.invertedStylus,
      ui.PointerDeviceKind.trackpad,
      ui.PointerDeviceKind.unknown,
    ]) {
      expect(
        InputModel.shouldHandleHoverPointerKind(kind, isAndroidPlatform: true),
        isFalse,
        reason: 'Android hover should reject $kind',
      );
    }

    expect(
      InputModel.shouldHandleHoverPointerKind(
        ui.PointerDeviceKind.mouse,
        isAndroidPlatform: false,
      ),
      isTrue,
    );
    for (final kind in const [
      ui.PointerDeviceKind.touch,
      ui.PointerDeviceKind.stylus,
      ui.PointerDeviceKind.invertedStylus,
      ui.PointerDeviceKind.trackpad,
      ui.PointerDeviceKind.unknown,
    ]) {
      expect(
        InputModel.shouldHandleHoverPointerKind(kind, isAndroidPlatform: false),
        isFalse,
        reason: 'Non-Android hover should reject $kind',
      );
    }
  });

  test('mouse hover, click, and drag paths stay intact while touch down/move/up stay isolated', () async {
    final input = _createInput();

    // Physical mouse hover switches to physical mouse mode and emits move.
    input.onPointHoverImage(const PointerHoverEvent(
      kind: ui.PointerDeviceKind.mouse,
      position: Offset(100, 120),
    ));
    expect(input.isPhysicalMouse.value, isTrue);
    expect(input.recorded, hasLength(1));
    expect(input.recorded.last.$1['type'], 'mousemove');
    expect(input.recorded.last.$2, const Offset(100, 120));

    // Stylus hover does not trigger mouse movement.
    input.onPointHoverImage(const PointerHoverEvent(
      kind: ui.PointerDeviceKind.stylus,
      position: Offset(140, 150),
    ));
    expect(input.recorded, hasLength(1));

    // Direct touch down resets physical mouse mode and does not send mouse events.
    input.onPointDownImage(const PointerDownEvent(
      kind: ui.PointerDeviceKind.touch,
      position: Offset(200, 210),
    ));
    input.onPointMoveImage(const PointerMoveEvent(
      kind: ui.PointerDeviceKind.touch,
      position: Offset(220, 230),
    ));
    input.onPointUpImage(const PointerUpEvent(
      kind: ui.PointerDeviceKind.touch,
      position: Offset(220, 230),
    ));
    expect(input.isPhysicalMouse.value, isFalse);
    expect(input.recorded, hasLength(1));

    // Non-Android touch hover stays ignored on VM.
    input.onPointHoverImage(const PointerHoverEvent(
      kind: ui.PointerDeviceKind.touch,
      position: Offset(250, 260),
    ));
    expect(input.isPhysicalMouse.value, isFalse);
    expect(input.recorded, hasLength(1));

    // Physical mouse click, drag, and release still work as before.
    input.onPointDownImage(const PointerDownEvent(
      kind: ui.PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
      position: Offset(300, 310),
    ));
    input.onPointMoveImage(const PointerMoveEvent(
      kind: ui.PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
      position: Offset(320, 330),
    ));
    input.onPointUpImage(const PointerUpEvent(
      kind: ui.PointerDeviceKind.mouse,
      position: Offset(320, 330),
    ));
    await Future<void>.delayed(Duration.zero);
    expect(input.isPhysicalMouse.value, isTrue);
    expect(input.recorded, hasLength(4));
    expect(input.recorded[1].$1['type'], 'mousedown');
    expect(input.recorded[2].$1['type'], 'mousemove');
    expect(input.recorded[2].$2, const Offset(320, 330));
    expect(input.recorded[3].$1['type'], 'mouseup');
  });

  test('trackpad pan-zoom forwards continuous and small deltas without noise or horizontal bleed', () {
    final binding = _Binding();
    platformFFI.setBindingForTesting(binding);
    final input = _createInput(platform: kPeerPlatformMacOS);

    input.onPointerPanZoomStart(const PointerPanZoomStartEvent(
      position: Offset(200, 200),
    ));
    // Dominant vertical swipe locks minor horizontal drift to 0.
    input.onPointerPanZoomUpdate(const PointerPanZoomUpdateEvent(
      position: Offset(200, 200),
      pan: Offset(0.3, 4.6),
      panDelta: Offset(0.3, 4.6),
      scale: 1.0,
    ));
    // Small continuous vertical delta (> 0.1) still emits 1 scroll unit.
    input.onPointerPanZoomUpdate(const PointerPanZoomUpdateEvent(
      position: Offset(200, 200),
      pan: Offset(0.3, 5.31),
      panDelta: Offset(0.0, 0.71),
      scale: 1.0,
    ));
    // Sub-threshold noise (< 0.1) is dropped.
    input.onPointerPanZoomUpdate(const PointerPanZoomUpdateEvent(
      position: Offset(200, 200),
      pan: Offset(0.3, 5.36),
      panDelta: Offset(0.0, 0.05),
      scale: 1.0,
    ));
    // Opposite direction (swipe up -> negative dy).
    input.onPointerPanZoomUpdate(const PointerPanZoomUpdateEvent(
      position: Offset(200, 200),
      pan: Offset(0.3, 1.36),
      panDelta: Offset(0.0, -4.0),
      scale: 1.0,
    ));

    expect(binding.sentMouse, [
      {'type': 'trackpad', 'x': '0', 'y': '4'},
      {'type': 'trackpad', 'x': '0', 'y': '1'},
      {'type': 'trackpad', 'x': '0', 'y': '-4'},
    ]);
  });

  testWidgets('trackpad pan-zoom sends remote scroll once without triggering touch canvas pan',
      (tester) async {
    final binding = _Binding();
    platformFFI.setBindingForTesting(binding);
    final session = _Session(platform: kPeerPlatformMacOS);
    _sessions.add(session);
    final input = _RecordingInputModel(WeakReference(session));
    session._inputModel = input;

    await tester.pumpWidget(MaterialApp(
      home: RawPointerMouseRegion(
        inputModel: input,
        child: RawTouchGestureDetectorRegion(
          ffi: session,
          child: const ColoredBox(
            color: Colors.transparent,
            child: SizedBox.expand(),
          ),
        ),
      ),
    ));

    // Seed lastDeviceKind = PointerDeviceKind.touch via a prior direct touch.
    final touch = await tester.startGesture(
      const Offset(100, 100),
      kind: ui.PointerDeviceKind.touch,
    );
    await touch.up();
    await tester.pumpAndSettle();
    binding.sentMouse.clear();

    // Send a trackpad two-finger scroll sequence while RawTouchGestureDetectorRegion is mounted.
    tester.binding.handlePointerEvent(const PointerPanZoomStartEvent(
      pointer: 42,
      position: Offset(200, 200),
    ));
    tester.binding.handlePointerEvent(const PointerPanZoomUpdateEvent(
      pointer: 42,
      position: Offset(200, 200),
      pan: Offset(0, 1.5),
      panDelta: Offset(0, 1.5),
      scale: 1.0,
    ));
    tester.binding.handlePointerEvent(const PointerPanZoomEndEvent(
      pointer: 42,
      position: Offset(200, 200),
    ));
    await tester.pump(const Duration(milliseconds: 50));

    // Sent remote scroll once; local canvas was never panned or scaled.
    expect(binding.sentMouse, [
      {'type': 'trackpad', 'x': '0', 'y': '1'},
    ]);
    expect(session.canvasModel.panXCalls, 0);
    expect(session.canvasModel.panYCalls, 0);
    expect(session.canvasModel.scaleCalls, 0);
  });

  testWidgets('direct two-finger touchscreen pinch/pan still reaches CustomTouchGestureRecognizer',
      (tester) async {
    int twoFingerUpdates = 0;
    await tester.pumpWidget(MaterialApp(
      home: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          CustomTouchGestureRecognizer: GestureRecognizerFactoryWithHandlers<
              CustomTouchGestureRecognizer>(
            () => CustomTouchGestureRecognizer(),
            (instance) {
              instance.onTwoFingerScaleUpdate = (_) {
                twoFingerUpdates++;
              };
            },
          ),
        },
        child: const SizedBox.expand(),
      ),
    ));

    // Trackpad PointerPanZoom must be rejected by CustomTouchGestureRecognizer.
    tester.binding.handlePointerEvent(const PointerPanZoomStartEvent(
      pointer: 77,
      position: Offset(200, 200),
    ));
    tester.binding.handlePointerEvent(const PointerPanZoomUpdateEvent(
      pointer: 77,
      position: Offset(200, 200),
      pan: Offset(0, 40),
      panDelta: Offset(0, 40),
      scale: 1.0,
    ));
    tester.binding.handlePointerEvent(const PointerPanZoomEndEvent(
      pointer: 77,
      position: Offset(200, 200),
    ));
    await tester.pump();
    expect(twoFingerUpdates, 0);

    // Direct two-finger touchscreen gesture still works.
    final f1 = await tester.startGesture(
      const Offset(180, 200),
      kind: ui.PointerDeviceKind.touch,
    );
    final f2 = await tester.startGesture(
      const Offset(220, 200),
      kind: ui.PointerDeviceKind.touch,
    );
    await f1.moveBy(const Offset(0, 40));
    await f2.moveBy(const Offset(0, 40));
    await f1.up();
    await f2.up();
    await tester.pump(const Duration(milliseconds: 250));
    expect(twoFingerUpdates, greaterThan(0));
  });

  testWidgets('Android scroll replay through touch and pan-zoom',
      (tester) async {
    final binding = _Binding();
    platformFFI.setBindingForTesting(binding);
    final session = _Session();
    _sessions.add(session);
    session.ffiModel.isAndroidLargeScreenMode = true;
    session._inputModel = _RecordingInputModel(WeakReference(session),
        android: true);
    await tester.pumpWidget(MaterialApp(
      home: RawPointerMouseRegion(
        inputModel: session.inputModel,
        child: RawTouchGestureDetectorRegion(
          ffi: session,
          child: const ColoredBox(
              color: Colors.transparent, child: SizedBox.expand()),
        ),
      ),
    ));

    final seed = await tester.startGesture(const Offset(100, 100));
    await tester.pump(const Duration(milliseconds: 150));
    await seed.cancel();
    await tester.pumpAndSettle();

    Future<int> replay(bool touch, int step,
        {int pause = 0,
        bool reverse = false,
        bool cancel = false,
        bool interrupt = false,
        double speed = 1}) async {
      await tester.pump(const Duration(milliseconds: 250));
      binding.sentMouse.clear();
      const p = Offset(200, 200);
      final start = tester.binding.clock.now().millisecondsSinceEpoch;
      Duration time(int ms) => Duration(milliseconds: start + ms);
      void send(PointerEvent e) => tester.binding.handlePointerEvent(e);
      final a = touch ? await tester.startGesture(p) : null;
      final b =
          touch ? await tester.startGesture(p + const Offset(80, 0)) : null;
      if (!touch) {
        send(PointerPanZoomStartEvent(
            pointer: 42, position: p, timeStamp: time(0)));
      }
      var pan = Offset.zero;
      for (var ms = step; ms <= 240; ms += step) {
        final delta = Offset(0,
            step * (ms <= 80 ? 1.0 : speed) * (reverse && ms > 192 ? -1 : 1));
        pan += delta;
        await tester.pump(Duration(milliseconds: step));
        if (touch) {
          await a!.moveBy(delta, timeStamp: time(ms));
          await b!.moveBy(delta, timeStamp: time(ms));
        } else {
          send(PointerPanZoomUpdateEvent(
              pointer: 42,
              position: p,
              pan: pan,
              panDelta: delta,
              timeStamp: time(ms)));
        }
      }
      await tester.pump(Duration(milliseconds: pause));
      final end = time(240 + pause);
      final count = binding.sentMouse.length;
      expect(count, greaterThan(0));
      if (touch) {
        if (cancel) {
          await a!.cancel(timeStamp: end);
          await b!.cancel(timeStamp: end);
        } else {
          await a!.up(timeStamp: end);
          await b!.up(timeStamp: end);
        }
      } else if (cancel) {
        send(PointerCancelEvent(pointer: 42, position: p, timeStamp: end));
      } else {
        send(PointerPanZoomEndEvent(pointer: 42, position: p, timeStamp: end));
      }
      if (interrupt) {
        final finger = await tester.startGesture(p);
        await finger.cancel();
      }
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(binding.sentMouse.every((m) => m['type'] == 'trackpad'), isTrue);
      final tail = binding.sentMouse
          .skip(count)
          .fold<int>(0, (v, e) => v + int.parse(e['y']));
      return tail;
    }

    // At 1000 logical pixels/s Flutter macOS fast friction travels 165.869 px.
    final tails = <int>[];
    for (final touch in [true, false]) {
      for (final step in [16, 8, 4]) {
        tails.add(await replay(touch, step));
      }
    }
    expect(tails.toSet(), hasLength(1));
    expect(tails, everyElement(closeTo(165.869, 1)));
    for (final touch in [true, false]) {
      expect(await replay(touch, 8, pause: 100), 0);
      expect(await replay(touch, 8, speed: 0.04), 0);
      expect(await replay(touch, 8, reverse: true), closeTo(-165.869, 1));
      expect(await replay(touch, 8, interrupt: true), 0);
      expect(await replay(touch, 8, cancel: true), 0);
    }
  });

  test('quantizeTrackpadDeltaWithRemainder preserves total displacement and resets on sign reversal', () {
    // Slow continuous scroll (0.35 dp * 120 = 42.0 dp): no +185% overspeed.
    var rem = Offset.zero;
    var sumSlow = 0;
    for (var i = 0; i < 120; i++) {
      final q = InputModel.quantizeTrackpadDeltaWithRemainder(
          const Offset(0, 0.35), rem);
      sumSlow += q.y;
      rem = q.remainder;
    }
    expect((sumSlow - 42).abs(), lessThanOrEqualTo(1));

    // Steady scroll (1.8 dp * 120 = 216.0 dp): exact displacement, zero lost pixels.
    rem = Offset.zero;
    var sumSteady = 0;
    for (var i = 0; i < 120; i++) {
      final q = InputModel.quantizeTrackpadDeltaWithRemainder(
          const Offset(0, 1.8), rem);
      sumSteady += q.y;
      rem = q.remainder;
    }
    expect(sumSteady, 216);

    // Direction reversal immediately drops opposite-sign remainder (0-frame reversal lag).
    final pos = InputModel.quantizeTrackpadDeltaWithRemainder(
        const Offset(0, 0.9), Offset.zero);
    expect(pos.y, 0);
    expect(pos.remainder.dy, closeTo(0.9, 1e-9));
    final rev = InputModel.quantizeTrackpadDeltaWithRemainder(
        const Offset(0, -1.2), pos.remainder);
    expect(rev.y, -1);
    expect(rev.remainder.dy, closeTo(-0.2, 1e-9));
  });
}
