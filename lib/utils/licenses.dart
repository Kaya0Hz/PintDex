import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const fontLicenseAssets = {
  'Black Ops One': 'assets/fonts/Black_Ops_One/OFL.txt',
  'Special Elite': 'assets/fonts/Special_Elite/LICENSE.txt',
};

/// Adds the bundled fonts' licenses (SIL OFL 1.1 and Apache 2.0) to the
/// licenses page, next to the packages Flutter lists by itself.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final entry in fontLicenseAssets.entries) {
      yield LicenseEntryWithLineBreaks([entry.key], await rootBundle.loadString(entry.value));
    }
  });
}
