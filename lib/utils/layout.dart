import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The widest Stats and Settings get: their panels and art look wrong
/// stretched across a desktop window.
const double readingPageMaxWidth = 640;

/// The side padding for a reading page's list: [minimum] on a phone, and on a
/// wider window enough to center the page. Padding the list, rather than
/// narrowing it, keeps scrolling working across the whole window.
double readingPageInset(BuildContext context, double minimum) {
  return math.max(minimum, (MediaQuery.sizeOf(context).width - readingPageMaxWidth) / 2);
}

/// How to say "tap" on this platform: phones are tapped, the desktop is
/// clicked. For the start of a sentence, see [tapWordCapitalized].
String get tapWord => defaultTargetPlatform == TargetPlatform.android ? 'tap' : 'click';

String get tapWordCapitalized => defaultTargetPlatform == TargetPlatform.android ? 'Tap' : 'Click';
