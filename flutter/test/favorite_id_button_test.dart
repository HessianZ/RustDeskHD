import 'package:flutter/material.dart';
import 'package:flutter_hbb/generated_bridge.dart' show RustdeskImpl;
import 'package:flutter_hbb/mobile/widgets/favorite_id_button.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _Favorites extends Fake implements RustdeskImpl {
  List<String> saved = const ['987654321'];

  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;
  @override
  Future<List<String>> mainGetFav({dynamic hint}) async => saved;
  @override
  Future<void> mainStoreFav({required List<String> favs, dynamic hint}) async {
    saved = favs;
  }
}

void main() {
  testWidgets(
      'Save offline IDs without connecting or replacing existing favorites',
      (tester) async {
    final store = _Favorites();
    platformFFI.setBindingForTesting(store);
    final input = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(focus.dispose);
    var shown = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Row(children: [
          Expanded(child: TextField(controller: input, focusNode: focus)),
          FavoriteIdButton(
            controller: input,
            focusNode: focus,
            onSaved: () => shown++,
          ),
        ]),
      ),
    ));

    Future<void> save(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.byIcon(Icons.star_border_rounded));
      await tester.pumpAndSettle();
    }

    await save('123 456 789');
    expect(focus.hasFocus, isFalse);
    expect(store.saved, ['987654321', '123456789']);
    await save('123456789');
    expect(store.saved, hasLength(2));
    final view = tester.view;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);
    view.devicePixelRatio = 1;
    view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    await save('Office-7');
    await save('   ');
    await save('123@host?key=value');
    expect(shown, 3);
    expect(store.saved, ['987654321', '123456789', 'Office-7']);
  });
}
