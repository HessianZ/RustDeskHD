import 'package:flutter_hbb/mobile/models/android_brand.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android default brand maps RustDesk to RustDeskHD', () {
    expect(
      androidDisplayAppName('RustDesk',
          isAndroidPlatform: true, displayNameOverride: ''),
      'RustDeskHD',
    );
  });

  test('Non-Android platforms keep base app name', () {
    expect(
      androidDisplayAppName('RustDesk',
          isAndroidPlatform: false, displayNameOverride: ''),
      'RustDesk',
    );
  });

  test('Custom client base name and explicit override are preserved', () {
    expect(
      androidDisplayAppName('CustomClient',
          isAndroidPlatform: true, displayNameOverride: ''),
      'CustomClient',
    );
    expect(
      androidDisplayAppName('RustDesk',
          isAndroidPlatform: true, displayNameOverride: 'RustDesk'),
      'RustDesk',
    );
  });
}
