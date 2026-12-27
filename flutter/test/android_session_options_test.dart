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
}
