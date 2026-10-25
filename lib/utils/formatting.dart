import 'package:flutter/material.dart';

String formatDateTime(BuildContext context, DateTime? value) {
  if (value == null) {
    return 'Not set';
  }
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(value)} at ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
}

String formatDate(BuildContext context, DateTime? value) {
  if (value == null) {
    return 'Not set';
  }
  return MaterialLocalizations.of(context).formatMediumDate(value);
}

/// Purchase dates picked without a time are stored at midnight, so midnight
/// shows as the date alone.
bool hasPurchaseTime(DateTime value) => value.hour != 0 || value.minute != 0;

String formatPurchaseDate(BuildContext context, DateTime? value) {
  if (value == null) {
    return 'Not set';
  }
  return hasPurchaseTime(value) ? formatDateTime(context, value) : formatDate(context, value);
}

String formatMoney(double? value) {
  return value == null ? 'Not set' : '\$${value.toStringAsFixed(2)}';
}

String fallbackText(String value) {
  return value.trim().isEmpty ? 'Not set' : value.trim();
}
