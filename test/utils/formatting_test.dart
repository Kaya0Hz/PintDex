import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// A context under [settings] (none: the defaults) and the phone's clock.
  Future<BuildContext> pumpContext(WidgetTester tester, {AppSettings? settings, bool use24Hour = false}) async {
    late BuildContext captured;
    Widget app = MaterialApp(
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: use24Hour), child: child!),
      home: Builder(builder: (context) {
        captured = context;
        return const SizedBox();
      }),
    );
    if (settings != null) {
      app = AppSettingsScope(settings: settings, child: app);
    }
    await tester.pumpWidget(app);
    return captured;
  }

  testWidgets('without settings, dates are day first', (tester) async {
    final context = await pumpContext(tester);
    expect(formatDateTime(context, DateTime(2026, 10, 1)), '1 Oct 2026');
    expect(formatDateTime(context, DateTime(2026, 10, 1, 18, 30)), '1 Oct 2026, 6:30 PM');
    expect(formatDateTime(context, DateTime(2026, 10, 1, 0, 5)), '1 Oct 2026, 12:05 AM');
    expect(formatDateTime(context, null), 'Not set');
  });

  testWidgets('month first', (tester) async {
    final context = await pumpContext(tester, settings: AppSettings()..dateStyle = DateStyle.monthFirst);
    expect(formatDateTime(context, DateTime(2026, 10, 1)), 'Oct 1, 2026');
    expect(formatDateTime(context, DateTime(2026, 10, 1, 18, 30)), 'Oct 1, 2026 at 6:30 PM');
    expect(formatDay(context, DateTime(2024, 3, 9), padDay: true), 'Mar 09, 2024');
  });

  testWidgets('times follow the phone 24-hour clock', (tester) async {
    final context = await pumpContext(tester, use24Hour: true);
    expect(formatDateTime(context, DateTime(2026, 10, 1, 18, 30)), '1 Oct 2026, 18:30');
    expect(formatTime(context, DateTime(2026, 10, 1, 7, 5)), '07:05');
    expect(formatCompactTime(context, DateTime(2026, 10, 1, 7, 5)), '07:05');
  });

  testWidgets('the compact card time on a 12-hour phone', (tester) async {
    final context = await pumpContext(tester);
    expect(formatCompactTime(context, DateTime(2026, 10, 1, 18, 5)), '6:05pm');
    expect(formatCompactTime(context, DateTime(2026, 10, 1, 0, 40)), '12:40am');
    expect(formatCompactTime(context, DateTime(2026, 10, 1, 12, 0, 1)), '12:00pm');
  });

  testWidgets('money uses the chosen symbol, kr after the amount', (tester) async {
    final settings = AppSettings();
    final context = await pumpContext(tester, settings: settings);
    expect(formatMoney(context, 4.5), '\$4.50');
    expect(formatMoney(context, null), 'Not set');
    for (final (symbol, expected) in [('€', '€4.50'), ('£', '£4.50'), ('¥', '¥4.50'), ('kr', '4.50 kr')]) {
      settings.currencySymbol = symbol;
      expect(formatMoney(context, 4.5), expected, reason: symbol);
    }
  });

  testWidgets('serving sizes in ml and US fl oz', (tester) async {
    final settings = AppSettings();
    final context = await pumpContext(tester, settings: settings);
    expect(formatServingSize(context, ProductFormat.can), 'CAN 355ML');
    expect(formatServingSize(context, ProductFormat.tallCan), 'TALL CAN 473ML');
    expect(formatServingSize(context, ProductFormat.other), 'OTHER');

    settings.volumeUnit = VolumeUnit.usFlOz;
    expect(formatServingSize(context, ProductFormat.can), 'CAN 12 OZ');
    expect(formatServingSize(context, ProductFormat.bottle), 'BOTTLE 11.5 OZ');
    expect(formatServingSize(context, ProductFormat.tallCan), 'TALL CAN 16 OZ');
    expect(formatServingSize(context, ProductFormat.glass), 'GLASS 16 OZ');
    expect(formatServingSize(context, ProductFormat.pint), 'PINT 19.2 OZ');
    expect(formatServingSize(context, ProductFormat.draft), 'DRAFT 16 OZ');
    expect(formatServingSize(context, ProductFormat.other), 'OTHER');
  });

  test('only exact midnight counts as no time', () {
    expect(hasTimeOfDay(DateTime(2026, 10, 1)), isFalse);
    expect(hasTimeOfDay(DateTime(2026, 10, 1, 0, 0, 12)), isTrue);
    expect(hasTimeOfDay(DateTime(2026, 10, 1, 0, 0, 0, 0, 7)), isTrue);
    expect(hasTimeOfDay(DateTime(2026, 10, 1, 13)), isTrue);
  });

  test('number fields take a point or a comma, and nothing unusable', () {
    const valid = {'2.50': 2.5, '2,50': 2.5, ' 7 ': 7.0, '0': 0.0, '.5': 0.5, ',5': 0.5, '6.': 6.0};
    valid.forEach((text, value) => expect(parseNumberInput(text), value, reason: text));
    for (final text in ['', ' ', 'abc', '-5', '1e999', '1e3', 'NaN', 'Infinity', '1.2.3', '1,234.50', '\$5', '.', List.filled(400, '9').join()]) {
      expect(parseNumberInput(text), isNull, reason: text);
    }
  });

  test('a price that can mean two amounts is spotted', () {
    for (final text in ['1,200', '1.200', '12,500', '999.999', ' 1,200 ']) {
      expect(isUnclearPrice(text), isTrue, reason: text);
    }
    for (final text in ['', '1200', '1,20', '1.2', '0,500', '0.125', '1,2000', '1200.500', '12', '4.50']) {
      expect(isUnclearPrice(text), isFalse, reason: text);
    }
  });
}
