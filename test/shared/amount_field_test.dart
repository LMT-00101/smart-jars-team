// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/shared/widgets/amount_field.dart';

void main() {
  Future<List<int?>> pump(WidgetTester tester) async {
    final values = <int?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AmountField(onChanged: values.add)),
      ),
    );
    return values;
  }

  testWidgets('shows default suggestions when empty', (tester) async {
    await pump(tester);
    expect(find.text('50.000'), findsOneWidget);
    expect(find.text('100.000'), findsOneWidget);
    expect(find.text('200.000'), findsOneWidget);
  });

  testWidgets('typing groups digits and updates suggestions', (tester) async {
    final values = await pump(tester);
    await tester.enterText(find.byType(TextFormField), '2');
    await tester.pump();
    expect(find.text('20.000'), findsOneWidget);
    expect(find.text('200.000'), findsOneWidget);
    expect(find.text('2.000.000'), findsOneWidget);
    expect(values.last, 2);

    await tester.enterText(find.byType(TextFormField), '1250000');
    await tester.pump();
    expect(find.widgetWithText(TextFormField, '1.250.000'), findsOneWidget);
    expect(values.last, 1250000);
  });

  testWidgets('tapping a suggestion fills the field', (tester) async {
    final values = await pump(tester);
    await tester.tap(find.text('100.000'));
    await tester.pump();
    expect(find.widgetWithText(TextFormField, '100.000'), findsOneWidget);
    expect(values.last, 100000);
  });

  group('ThousandsInputFormatter', () {
    TextEditingValue format(String text) => ThousandsInputFormatter()
        .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text));

    test('keeps digits only and strips leading zeros', () {
      expect(format('1a2.3 4').text, '1.234');
      expect(format('000500').text, '500');
      expect(format('').text, '');
    });

    test('rejects more than 13 digits', () {
      const old = TextEditingValue(text: '1');
      final result = ThousandsInputFormatter().formatEditUpdate(
        old,
        const TextEditingValue(text: '12345678901234'),
      );
      expect(result, old);
    });
  });

  group('initialValue', () {
    Future<List<int?>> pumpWith(WidgetTester tester, int initial) async {
      final values = <int?>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AmountField(onChanged: values.add, initialValue: initial),
          ),
        ),
      );
      return values;
    }

    testWidgets('shows the amount without suggestion chips', (tester) async {
      final values = await pumpWith(tester, 360000);
      expect(find.widgetWithText(TextFormField, '360.000'), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);
      expect(find.text('360.000.000'), findsNothing);
      expect(find.text('3.600.000.000'), findsNothing);
      expect(values, isEmpty);
    });

    testWidgets('suggestions come back once the user edits it', (tester) async {
      final values = await pumpWith(tester, 360000);
      await tester.enterText(find.byType(TextFormField), '36');
      await tester.pump();
      expect(find.text('36.000'), findsOneWidget);
      expect(find.text('360.000'), findsOneWidget);
      expect(find.text('3.600.000'), findsOneWidget);
      expect(values.last, 36);

      await tester.enterText(find.byType(TextFormField), '');
      await tester.pump();
      expect(find.text('50.000'), findsOneWidget);
    });

    testWidgets('validator receives the initial value', (tester) async {
      final key = GlobalKey<FormState>();
      int? seen;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: key,
              child: AmountField(
                onChanged: (_) {},
                initialValue: 95000,
                validator: (v) {
                  seen = v;
                  return null;
                },
              ),
            ),
          ),
        ),
      );
      key.currentState!.validate();
      expect(seen, 95000);
    });
  });
}
