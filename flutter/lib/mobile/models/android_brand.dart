import 'package:flutter_hbb/common.dart';

const String kAndroidDisplayAppNameOverride =
    String.fromEnvironment('RUSTDESK_ANDROID_DISPLAY_NAME');

String androidDisplayAppName(
  String baseAppName, {
  bool? isAndroidPlatform,
  String displayNameOverride = kAndroidDisplayAppNameOverride,
}) {
  final override = displayNameOverride.trim();
  if (override.isNotEmpty) {
    return override;
  }
  final android = isAndroidPlatform ?? isAndroid;
  if (android && baseAppName == 'RustDesk') {
    return 'RustDeskHD';
  }
  return baseAppName;
}
