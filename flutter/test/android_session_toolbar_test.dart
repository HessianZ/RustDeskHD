import 'package:flutter/material.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/mobile/widgets/android_session_toolbar.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends Fake implements RustdeskImpl {
  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;
}

void main() {
  late bool expanded;
  late bool ready;
  late StateSetter update;
  late int remoteTaps;
  Future<void> mount(WidgetTester t, {bool reducedMotion = false}) async {
    platformFFI.setBindingForTesting(_Binding());
    expanded = true;
    ready = false;
    remoteTaps = 0;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: false),
      home: Scaffold(body: StatefulBuilder(builder: (context, setState) {
        update = setState;
        return Stack(fit: StackFit.expand, children: [
          GestureDetector(
              behavior: HitTestBehavior.opaque, onTap: () => remoteTaps++),
          Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(disableAnimations: reducedMotion),
                child: AndroidSessionToolbar(
                  ready: ready,
                  expanded: expanded,
                  onToggle: () => setState(() => expanded = !expanded),
                  actions: Row(children: [
                    for (final icon in [
                      Icons.clear,
                      Icons.tv,
                      Icons.keyboard,
                      Icons.touch_app,
                      Icons.message,
                      Icons.more_vert
                    ])
                      IconButton(
                          onPressed: () {},
                          icon: Icon(icon, color: Colors.white)),
                  ]),
                ),
              )),
        ]);
      })),
    ));
  }

  testWidgets('first frame starts one collapse into the bottom-right handle',
      (t) async {
    await mount(t);
    await t.pump(const Duration(seconds: 5));
    expect(expanded, isTrue);
    update(() => ready = true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 999));
    expect(find.byIcon(Icons.tv), findsOneWidget);
    final arrow = find.byIcon(Icons.expand_more);
    final start = t.getCenter(arrow);
    await t.pump(const Duration(milliseconds: 1));
    await t.pump(const Duration(milliseconds: 190));
    final middle = t.getCenter(arrow);
    expect(middle.dy, lessThan(start.dy));
    await t.pumpAndSettle();
    expect(t.getCenter(arrow), const Offset(760, 560));
    expect(middle.dy, greaterThan(t.getCenter(arrow).dy));
    expect(find.byIcon(Icons.tv), findsNothing);
    await t.tapAt(const Offset(70, 575));
    expect(remoteTaps, 1);
    await t.tap(arrow);
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 6));
    expect(find.byIcon(Icons.tv), findsOneWidget);
    expect(remoteTaps, 1);
    await t.tap(arrow);
    await t.pumpAndSettle();
    expect(expanded, isFalse);
  });

  testWidgets('using the toolbar cancels auto-hide in a narrow session',
      (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await mount(t);
    update(() => ready = true);
    await t.pump();
    await t.tap(find.byIcon(Icons.tv));
    await t.pump(const Duration(seconds: 4));
    expect(expanded, isTrue);
    expect(remoteTaps, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('waits for foreground and respects reduced motion', (t) async {
    await mount(t, reducedMotion: true);
    update(() => ready = true);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump(const Duration(seconds: 4));
    expect(expanded, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 1));
    expect(find.byIcon(Icons.tv), findsNothing);
    expect(expanded, isFalse);
  });
}
