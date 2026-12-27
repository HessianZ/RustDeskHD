import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/generated_bridge.dart' show RustdeskImpl;
import 'package:flutter_hbb/mobile/widgets/android_session_options.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends Fake implements RustdeskImpl {
  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;
}

void main() {
  testWidgets('Display settings reflow while keeping keyboard controls visible',
      (tester) async {
    platformFFI.setBindingForTesting(_Binding());
    final view = tester.view;
    view.devicePixelRatio = 1;
    addTearDown(view.resetDevicePixelRatio);
    addTearDown(view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    view.physicalSize = const Size(1557, 973);
    await tester.pumpWidget(MaterialApp(
      home: CustomAlertDialog(
        contentBoxConstraints: const BoxConstraints(maxWidth: 1100),
        content: AndroidSessionOptions(
          close: () {},
          keyboard: const [Text('Command ⇄ Option')],
          screen: const [Text('Large screen')],
          quality: const [Text('Balanced')],
          codecs: const [],
          general: const [Text('Mute')],
          displays: const [],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    Offset position(String title) => tester.getTopLeft(find.text(title));
    expect(position('Keyboard').dx, lessThan(position('Image Quality').dx));
    expect(position('Image Quality').dx, lessThan(position('General').dx));
    expect(find.text('Codec'), findsNothing);
    view.physicalSize = const Size(880, 520);
    await tester.pumpAndSettle();
    expect(position('Keyboard').dx, position('General').dx);
    expect(position('General').dx, lessThan(position('Image Quality').dx));
    view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.65;
    await tester.pumpAndSettle();
    expect(position('Keyboard').dx, position('Image Quality').dx);
    expect(find.text('Command ⇄ Option').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Landscape tablet fits display options without scrolling',
      (tester) async {
    platformFFI.setBindingForTesting(_Binding());
    final view = tester.view;
    view.devicePixelRatio = 2.5;
    view.physicalSize = const Size(2560, 1600);
    addTearDown(view.resetDevicePixelRatio);
    addTearDown(view.resetPhysicalSize);

    Widget option(String label) => RadioListTile<String>(
          title: Text(label),
          value: label,
          groupValue: 'Auto',
          visualDensity: VisualDensity.compact,
          contentPadding: EdgeInsets.zero,
          onChanged: (_) {},
        );
    await tester.pumpWidget(MaterialApp(
      theme: MyTheme.lightTheme,
      home: CustomAlertDialog(
        contentBoxConstraints: const BoxConstraints(maxWidth: 1100),
        content: AndroidSessionOptions(
          close: () {},
          keyboard: const [ListTile(title: Text('Alt + Tab / Meta + Tab'))],
          screen: [option('Large screen'), option('Small screen')],
          quality: [for (var i = 0; i < 4; i++) option('Quality $i')],
          codecs: [
            for (final codec in ['Auto', 'VP8', 'VP9', 'AV1', 'H264', 'H265'])
              option(codec),
          ],
          general: [for (var i = 0; i < 9; i++) option('Setting $i')],
          displays: const [
            Column(children: [
              Icon(Icons.shield, size: 48),
              SizedBox(height: 4),
              Text('加密直连 (TCP)', style: TextStyle(fontSize: 12)),
            ]),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final viewport = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(Scrollable));
    expect(
        tester.state<ScrollableState>(viewport.first).position.maxScrollExtent,
        0);
    expect(find.text('H265').hitTestable(), findsOneWidget);
    expect(find.text('Setting 8').hitTestable(), findsOneWidget);
    final label = find.text('加密直连 (TCP)');
    expect(label.hitTestable(), findsOneWidget);
    final card =
        find.ancestor(of: label, matching: find.byType(Container)).first;
    final gap = tester.getBottomLeft(card).dy - tester.getBottomLeft(label).dy;
    expect(gap, greaterThanOrEqualTo(10));
    expect(tester.takeException(), isNull);
  });
}
