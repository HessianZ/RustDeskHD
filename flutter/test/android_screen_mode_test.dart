import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart' show AccessibilityListener, SessionID;
import 'package:flutter_hbb/common/widgets/gestures.dart';
import 'package:flutter_hbb/common/widgets/remote_input.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/mobile/models/android_screen_mode.dart';
import 'package:flutter_hbb/mobile/widgets/gesture_help.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

class _TestBinding extends Fake implements RustdeskImpl {
  final options = <String, String>{};
  final sentMouse = <Map<String, dynamic>>[];

  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;

  @override
  String getLocalFlutterOption({required String k, dynamic hint}) =>
      options[k] ?? '';

  @override
  Future<void> setLocalFlutterOption(
      {required String k, required String v, dynamic hint}) async {
    options[k] = v;
  }

  @override
  Future<void> sessionSendMouse(
      {required SessionID sessionId, required String msg, dynamic hint}) async {
    sentMouse.add(Map<String, dynamic>.from(json.decode(msg)));
  }

  @override
  Future<void> sessionSendPointer(
      {required SessionID sessionId, required String msg, dynamic hint}) async {}

  @override
  Future<String?> sessionGetViewStyle(
          {required SessionID sessionId, dynamic hint}) async =>
      kRemoteViewStyleOriginal;

  @override
  Future<String?> sessionGetScrollStyle(
          {required SessionID sessionId, dynamic hint}) async =>
      'scrollauto';
}

class _PeerInfo extends Fake implements PeerInfo {
  @override
  String platform;

  _PeerInfo(this.platform);
}

class _VirtualMouseMode extends Fake implements VirtualMouseMode {
  @override
  bool get showVirtualMouse => false;

  @override
  bool get showVirtualJoystick => false;

  @override
  double get virtualMouseScale => 1.0;
}

class _FfiModel extends Fake implements FfiModel {
  @override
  final PeerInfo pi;

  bool largeScreen;
  bool _touchMode;

  _FfiModel({
    this.largeScreen = true,
    bool touchMode = false,
    String platform = kPeerPlatformMacOS,
  })  : _touchMode = touchMode,
        pi = _PeerInfo(platform);

  @override
  bool get isAndroidLargeScreenMode => largeScreen;

  @override
  bool get touchMode => _touchMode;

  @override
  bool get effectiveTouchMode => largeScreen || _touchMode;

  @override
  bool get viewOnly => false;

  @override
  bool get showMyCursor => false;

  @override
  bool get keyboard => true;

  @override
  bool get isPeerMobile => false;

  @override
  bool get isPeerAndroid => false;

  @override
  Rect? get rect => const Rect.fromLTWH(0, 0, 3456, 2234);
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
  final movedTo = <Offset>[];
  final panCalls = <Offset>[];

  @override
  bool shouldBlock(double x, double y) => false;

  @override
  Future<bool> move(double x, double y) async {
    movedTo.add(Offset(x, y));
    return true;
  }

  @override
  updatePan(Offset delta, Offset localPosition, bool touchMode) async {
    panCalls.add(localPosition);
  }

  @override
  bool isInRemoteRect(Offset pos) => true;

  @override
  bool get lastIsBlocked => false;

  @override
  void trySetRemoteWindowCoords() {}

  @override
  void clearRemoteWindowCoords() {}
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

  _Session({bool largeScreen = true, bool touchMode = false})
      : ffiModel = _FfiModel(largeScreen: largeScreen, touchMode: touchMode);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('screen mode defaults by shortestSide and never overwrites explicit persisted choice', () async {
    final binding = _TestBinding();
    platformFFI.setBindingForTesting(binding);

    // Unset: Pad (973 dp >= 600 dp) -> large; Phone (390 dp < 600 dp) -> small.
    expect(loadPersistedAndroidScreenMode(shortestSideDp: 973.0),
        AndroidScreenMode.large);
    expect(loadPersistedAndroidScreenMode(shortestSideDp: 390.0),
        AndroidScreenMode.small);

    // Explicit small choice persists even on a large-screen Pad.
    await savePersistedAndroidScreenMode(AndroidScreenMode.small);
    expect(binding.options[kAndroidScreenModeOption], 'small');
    expect(loadPersistedAndroidScreenMode(shortestSideDp: 973.0),
        AndroidScreenMode.small);

    // Explicit large choice persists even on a small-screen phone.
    await savePersistedAndroidScreenMode(AndroidScreenMode.large);
    expect(binding.options[kAndroidScreenModeOption], 'large');
    expect(loadPersistedAndroidScreenMode(shortestSideDp: 390.0),
        AndroidScreenMode.large);
  });

  testWidgets('large-screen mode: two-finger touch swipe scrolls remote at focal point without clicking or panning canvas',
      (tester) async {
    final binding = _TestBinding();
    platformFFI.setBindingForTesting(binding);
    final session = _Session(largeScreen: true, touchMode: false);
    final input = InputModel(WeakReference(session));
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

    // Seed touch device kind via two fingers landing and swiping down together.
    final f1 = await tester.startGesture(
      const Offset(280, 200),
      kind: ui.PointerDeviceKind.touch,
    );
    final f2 = await tester.startGesture(
      const Offset(320, 200),
      kind: ui.PointerDeviceKind.touch,
    );
    await f1.moveBy(const Offset(0, 30));
    await f2.moveBy(const Offset(0, 30));
    await f1.moveBy(const Offset(0, 30));
    await f2.moveBy(const Offset(0, 30));
    await f1.up();
    await f2.up();
    await tester.pump(const Duration(milliseconds: 250));

    // Cursor was positioned at the two-finger focal point without any left click.
    expect(session.cursorModel.movedTo, isNotEmpty);
    expect(session.cursorModel.movedTo.first.dx, closeTo(300, 10));

    // Remote received trackpad scroll events and ZERO mouse button down/up events.
    final trackpadEvents =
        binding.sentMouse.where((m) => m['type'] == 'trackpad').toList();
    final buttonEvents = binding.sentMouse
        .where((m) => m['type'] == 'down' || m['type'] == 'up')
        .toList();
    expect(trackpadEvents, isNotEmpty);
    expect(trackpadEvents.every((m) => int.parse(m['y']) > 0), isTrue);
    expect(buttonEvents, isEmpty);

    // Local canvas was never panned or scaled.
    expect(session.canvasModel.panXCalls, 0);
    expect(session.canvasModel.panYCalls, 0);
    expect(session.canvasModel.scaleCalls, 0);
  });

  testWidgets('large-screen mode: single-finger tap clicks directly at touch position even when touchMode is false',
      (tester) async {
    final binding = _TestBinding();
    platformFFI.setBindingForTesting(binding);
    final session = _Session(largeScreen: true, touchMode: false);
    final input = InputModel(WeakReference(session));
    session._inputModel = input;

    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => AccessibilityListener(child: child),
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

    final tap = await tester.startGesture(
      const Offset(240, 180),
      kind: ui.PointerDeviceKind.touch,
    );
    await tap.up();
    await tester.pump(const Duration(milliseconds: 350));

    expect(session.cursorModel.movedTo, contains(const Offset(240, 180)));
    expect(
      binding.sentMouse.map((m) => (m['type'], m['buttons'])).toList(),
      [('down', 'left'), ('up', 'left')],
    );

    // A full-size contact on the Huawei M6 is still a single finger.
    binding.sentMouse.clear();
    const position = Offset(320, 200);
    tester.binding.handlePointerEvent(const PointerDownEvent(
        pointer: 4, size: 1, position: position));
    await tester.pump(const Duration(milliseconds: 71));
    tester.binding.handlePointerEvent(const PointerUpEvent(
        pointer: 4, size: 1, position: position));
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      binding.sentMouse.map((m) => (m['type'], m['buttons'])).toList(),
      [('down', 'left'), ('up', 'left')],
    );
    expect(session.cursorModel.movedTo.last, position);
  });

  testWidgets('three-finger gesture is not claimed when three-finger callback is disabled',
      (tester) async {
    int oneFinger = 0;
    int twoFinger = 0;
    await tester.pumpWidget(MaterialApp(
      home: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          CustomTouchGestureRecognizer: GestureRecognizerFactoryWithHandlers<
              CustomTouchGestureRecognizer>(
            () => CustomTouchGestureRecognizer(
              supportedDevices: kTouchBasedDeviceKinds,
            ),
            (instance) {
              instance
                ..onOneFingerPanUpdate = (_) {
                  oneFinger++;
                }
                ..onTwoFingerScaleUpdate = (_) {
                  twoFinger++;
                }
                ..onThreeFingerVerticalDragUpdate = null;
            },
          ),
        },
        child: const SizedBox.expand(),
      ),
    ));

    final f1 = await tester.startGesture(const Offset(180, 200),
        kind: ui.PointerDeviceKind.touch);
    final f2 = await tester.startGesture(const Offset(220, 200),
        kind: ui.PointerDeviceKind.touch);
    final f3 = await tester.startGesture(const Offset(260, 200),
        kind: ui.PointerDeviceKind.touch);
    await f1.moveBy(const Offset(0, 40));
    await f2.moveBy(const Offset(0, 40));
    await f3.moveBy(const Offset(0, 40));
    await f1.up();
    await f2.up();
    await f3.up();
    await tester.pump(const Duration(milliseconds: 250));

    expect(oneFinger, 0);
    expect(twoFinger, 0);
  });

  testWidgets('GestureHelp shows Large/Small screen switch and updates hints on toggle',
      (tester) async {
    final binding = _TestBinding();
    platformFFI.setBindingForTesting(binding);
    AndroidScreenMode? changedTo;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: GestureHelp(
            touchMode: false,
            onTouchModeChange: (_) {},
            virtualMouseMode: _VirtualMouseMode(),
            androidScreenMode: AndroidScreenMode.large,
            onAndroidScreenModeChange: (mode) => changedTo = mode,
          ),
        ),
      ),
    ));

    expect(find.text('Large screen'), findsOneWidget);
    expect(find.text('Small screen'), findsOneWidget);
    expect(find.text('Mouse Wheel'), findsOneWidget);
    expect(find.text('Canvas Move'), findsNothing);
    expect(find.text('Mouse mode'), findsNothing);

    await tester.tap(find.text('Small screen'));
    await tester.pumpAndSettle();

    expect(changedTo, AndroidScreenMode.small);
    expect(find.text('Mouse mode'), findsOneWidget);
    expect(find.text('Canvas Move'), findsOneWidget);
    expect(find.text('Canvas Zoom'), findsOneWidget);
  });

  test('CanvasModel fits adaptively and blocks pan/zoom in large-screen mode', () async {
    final binding = _TestBinding();
    platformFFI.setBindingForTesting(binding);
    final session = _Session(largeScreen: true);
    session._inputModel = InputModel(WeakReference(session));
    final canvas = CanvasModel(WeakReference(session));

    await canvas.updateViewStyle(refreshMousePos: false, force: true);
    final fittedX = canvas.x;
    final fittedY = canvas.y;
    final fittedScale = canvas.scale;
    expect(canvas.viewStyle.style, kRemoteViewStyleAdaptive);

    // Panning and scaling must be no-ops in large-screen mode.
    canvas.panX(120);
    canvas.panY(-80);
    canvas.updateScale(2.0, const Offset(200, 200));
    expect(canvas.x, fittedX);
    expect(canvas.y, fittedY);
    expect(canvas.scale, fittedScale);

    // Switching to small-screen mode re-enables pan and applies session view style.
    session.ffiModel.largeScreen = false;
    await canvas.updateViewStyle(refreshMousePos: false, force: true);
    expect(canvas.viewStyle.style, kRemoteViewStyleOriginal);
    final smallX = canvas.x;
    canvas.panX(50);
    expect(canvas.x, smallX + 50);

    // Switching back to large-screen mode resets pan offset and re-fits adaptively.
    session.ffiModel.largeScreen = true;
    await canvas.updateViewStyle(refreshMousePos: false, force: true);
    expect(canvas.viewStyle.style, kRemoteViewStyleAdaptive);
    expect(canvas.x, fittedX);
    expect(canvas.y, fittedY);
    expect(canvas.scale, fittedScale);
  });

  testWidgets('large-screen mode: asymmetric two-finger landing releases any started left drag and leaves no stuck button',
      (tester) async {
    final binding = _TestBinding();
    platformFFI.setBindingForTesting(binding);
    final session = _Session(largeScreen: true, touchMode: false);
    final input = InputModel(WeakReference(session));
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

    // Finger 1 moves far enough to start a one-finger drag before finger 2 lands.
    final f1 = await tester.startGesture(
      const Offset(280, 200),
      kind: ui.PointerDeviceKind.touch,
    );
    await f1.moveBy(const Offset(0, 25));
    await f1.moveBy(const Offset(0, 15));
    final f2 = await tester.startGesture(
      const Offset(320, 240),
      kind: ui.PointerDeviceKind.touch,
    );
    await f1.moveBy(const Offset(0, 30));
    await f2.moveBy(const Offset(0, 30));
    await f1.moveBy(const Offset(0, 30));
    await f2.moveBy(const Offset(0, 30));
    await f1.up();
    await f2.up();
    await tester.pump(const Duration(milliseconds: 250));

    final downs =
        binding.sentMouse.where((m) => m['type'] == 'down').length;
    final ups = binding.sentMouse.where((m) => m['type'] == 'up').length;
    expect(downs, ups);
    expect(
      binding.sentMouse.where((m) => m['type'] == 'trackpad'),
      isNotEmpty,
    );
    expect(session.canvasModel.panYCalls, 0);
  });
}
