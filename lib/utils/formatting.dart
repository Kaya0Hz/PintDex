import 'package:flutter/material.dart';

String formatDateTime(BuildContext context, DateTime? value) {
  if (value == null) {
    return 'Not set';
  }
  // With the year: old beers re-entered from screenshots span years.
  final localizations = MaterialLocalizations.of(context);
  if (!hasTimeOfDay(value)) {
    return localizations.formatShortDate(value);
  }
  return '${localizations.formatShortDate(value)} at ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
}

String formatDate(BuildContext context, DateTime? value) {
  if (value == null) {
    return 'Not set';
  }
  return MaterialLocalizations.of(context).formatShortDate(value);
}

/// Dates picked without a time (purchase dates, past drinks) are stored at
/// exactly midnight, so exact midnight means "no time": it shows as the day.
/// A drink logged with DRINK carries seconds, so it never lands here.
bool hasTimeOfDay(DateTime value) =>
    value.hour != 0 || value.minute != 0 || value.second != 0 || value.millisecond != 0 || value.microsecond != 0;

String formatMoney(double? value) {
  return value == null ? 'Not set' : '\$${value.toStringAsFixed(2)}';
}

String fallbackText(String value) {
  return value.trim().isEmpty ? 'Not set' : value.trim();
}
