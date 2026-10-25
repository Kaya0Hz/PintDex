import 'package:beer_tracker/services/app_settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A light buzz for DRINK and picking up a card, unless Settings turns it
/// off. Needs no permission.
void lightHaptic(BuildContext context) {
  if (AppSettingsScope.read(context)?.haptics ?? true) {
    HapticFeedback.lightImpact();
  }
}
