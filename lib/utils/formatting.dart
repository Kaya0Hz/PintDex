import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:flutter/material.dart';

const _shortMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateStyle _dateStyle(BuildContext context) => AppSettingsScope.maybeOf(context)?.dateStyle ?? DateStyle.dayFirst;

bool _use24Hour(BuildContext context) => MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? false;

/// The day in the chosen style, with the year (old beers re-entered from
/// screenshots span years): "1 Oct 2026" or "Oct 1, 2026". [padDay] writes
/// "01 Oct 2026", as the back of the card does.
String formatDay(BuildContext context, DateTime value, {bool padDay = false}) {
  final day = padDay ? value.day.toString().padLeft(2, '0') : '${value.day}';
  final month = _shortMonths[value.month - 1];
  return switch (_dateStyle(context)) {
    DateStyle.dayFirst => '$day $month ${value.year}',
    DateStyle.monthFirst => '$month $day, ${value.year}',
  };
}

/// "6:30 PM", or "18:30" when the phone uses the 24-hour clock.
String formatTime(BuildContext context, DateTime value) {
  return MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(value), alwaysUse24HourFormat: _use24Hour(context));
}

/// The short time the card front fits in: "6:30pm", or "18:30".
String formatCompactTime(BuildContext context, DateTime value) {
  final minute = value.minute.toString().padLeft(2, '0');
  if (_use24Hour(context)) {
    return '${value.hour.toString().padLeft(2, '0')}:$minute';
  }
  final hour = value.hour == 0 ? 12 : value.hour > 12 ? value.hour - 12 : value.hour;
  return '$hour:$minute${value.hour >= 12 ? 'pm' : 'am'}';
}

String formatDateTime(BuildContext context, DateTime? value) {
  if (value == null) {
    return 'Not set';
  }
  final day = formatDay(context, value);
  if (!hasTimeOfDay(value)) {
    return day;
  }
  final time = formatTime(context, value);
  return switch (_dateStyle(context)) {
    DateStyle.dayFirst => '$day, $time',
    DateStyle.monthFirst => '$day at $time',
  };
}

/// Dates picked without a time (purchase dates, past drinks) are stored at
/// exactly midnight, so exact midnight means "no time": it shows as the day.
/// A drink logged with DRINK carries seconds, so it never lands here.
bool hasTimeOfDay(DateTime value) =>
    value.hour != 0 || value.minute != 0 || value.second != 0 || value.millisecond != 0 || value.microsecond != 0;

final _plainNumber = RegExp(r'^(\d+([.,]\d*)?|[.,]\d+)$');

/// A number typed into a field, with "." or "," as the decimal mark. Null
/// when it is empty or not a plain, finite, non-negative number.
double? parseNumberInput(String text) {
  final trimmed = text.trim();
  if (!_plainNumber.hasMatch(trimmed)) {
    return null;
  }
  final value = double.tryParse(trimmed.replaceFirst(',', '.'));
  return value != null && value.isFinite ? value : null;
}

final _unclearThousands = RegExp(r'^[1-9]\d{0,2}[.,]\d{3}$');

/// Whether a price could mean two amounts: "1,200" is twelve hundred to some
/// people and 1.20 to others.
bool isUnclearPrice(String text) => _unclearThousands.hasMatch(text.trim());

String formatMoney(BuildContext context, double? value) {
  if (value == null) {
    return 'Not set';
  }
  final symbol = AppSettingsScope.maybeOf(context)?.currencySymbol ?? currencySymbols.first;
  final amount = value.toStringAsFixed(2);
  return symbol == 'kr' ? '$amount kr' : '$symbol$amount';
}

const _servingMillilitres = {
  ProductFormat.can: 355,
  ProductFormat.bottle: 341,
  ProductFormat.tallCan: 473,
  ProductFormat.glass: 473,
  ProductFormat.pint: 568,
  ProductFormat.draft: 473,
};

const _millilitresPerUsFlOz = 29.5735;

/// The serving with its size, for the back of the card: "CAN 355ML" or
/// "CAN 12 OZ" (US fl oz, to one decimal: a 341ml bottle is 11.5 oz).
String formatServingSize(BuildContext context, ProductFormat format) {
  final ml = _servingMillilitres[format];
  final name = format.label.toUpperCase();
  if (ml == null) {
    return name;
  }
  final unit = AppSettingsScope.maybeOf(context)?.volumeUnit ?? VolumeUnit.ml;
  if (unit == VolumeUnit.ml) {
    return '$name ${ml}ML';
  }
  final ounces = (ml / _millilitresPerUsFlOz * 10).round() / 10;
  final text = ounces == ounces.roundToDouble() ? ounces.toStringAsFixed(0) : ounces.toStringAsFixed(1);
  return '$name $text OZ';
}
