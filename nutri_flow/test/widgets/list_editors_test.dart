import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/ingredient.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/widgets/list_editors.dart';

void main() {
  testWidgets('saving a preparation after the editor left the tree is safe', (
    tester,
  ) async {
    final showEditor = ValueNotifier(true);
    addTearDown(showEditor.dispose);
    var emitted = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildInkTheme(Brightness.light),
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: showEditor,
            builder: (context, show, _) => show
                ? SingleChildScrollView(
                    child: IngredientEditor(
                      initial: const [
                        Ingredient(item: 'أرز', amount: '100', unit: 'غ'),
                      ],
                      onChanged: (_) => emitted++,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );

    await tester.tap(find.text('+ طريقة تحضير لهذا المكوّن'));
    await tester.pumpAndSettle();
    expect(find.text('حفظ التحضير'), findsOneWidget);

    // The page under the sheet is replaced (say, the session gate swapped
    // it) while the sheet is still up.
    showEditor.value = false;
    await tester.pump();

    await tester.tap(find.text('حفظ التحضير'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(emitted, 0);
  });

  testWidgets('a saved preparation is shown on its line and emitted', (
    tester,
  ) async {
    List<Ingredient>? last;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildInkTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: IngredientEditor(
              initial: const [Ingredient(item: 'أرز')],
              onChanged: (v) => last = v,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('+ طريقة تحضير لهذا المكوّن'));
    await tester.pumpAndSettle();
    // One sub-ingredient, then save.
    await tester.tap(find.text('إضافة مكوّن').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(TextField),
          )
          .first,
      'ماء',
    );
    await tester.tap(find.text('حفظ التحضير'));
    await tester.pumpAndSettle();

    expect(find.textContaining('تحضير: 1 مكوّنات'), findsOneWidget);
    expect(last?.single.sub?.ingredients.single.item, 'ماء');
  });
}
