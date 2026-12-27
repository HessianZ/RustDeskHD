import 'dart:ui' as ui;

import 'package:flutter_hbb/models/platform_model.dart';

const String kAndroidScreenModeOption = 'android-screen-mode';
const String kAndroidScreenModeLargeValue = 'large';
const String kAndroidScreenModeSmallValue = 'small';

/// Standard Android tablet breakpoint in logical dp (Material / WindowSizeClass).
const double kAndroidLargeScreenMinShortestSideDp = 600.0;

enum AndroidScreenMode {
  large,
  small;

  String get optionValue => switch (this) {
        AndroidScreenMode.large => kAndroidScreenModeLargeValue,
        AndroidScreenMode.small => kAndroidScreenModeSmallValue,
      };
}

/// Resolves the active Android screen mode without overwriting an explicit
/// persisted choice. Only falls back to screen-size detection when unset.
AndroidScreenMode resolveAndroidScreenMode({
  required String storedValue,
  required double shortestSideDp,
}) {
  if (storedValue == kAndroidScreenModeLargeValue) {
    return AndroidScreenMode.large;
  }
  if (storedValue == kAndroidScreenModeSmallValue) {
    return AndroidScreenMode.small;
  }
  return shortestSideDp >= kAndroidLargeScreenMinShortestSideDp
      ? AndroidScreenMode.large
      : AndroidScreenMode.small;
}

double currentLogicalShortestSideDp() {
  final views = ui.PlatformDispatcher.instance.views;
  if (views.isEmpty) return 0.0;
  final view = views.first;
  final dpr = view.devicePixelRatio;
  if (dpr <= 0) return 0.0;
  return view.physicalSize.shortestSide / dpr;
}

AndroidScreenMode loadPersistedAndroidScreenMode({double? shortestSideDp}) {
  final stored =
      bind.getLocalFlutterOption(k: kAndroidScreenModeOption).trim();
  return resolveAndroidScreenMode(
    storedValue: stored,
    shortestSideDp: shortestSideDp ?? currentLogicalShortestSideDp(),
  );
}

Future<void> savePersistedAndroidScreenMode(AndroidScreenMode mode) async {
  await bind.setLocalFlutterOption(
    k: kAndroidScreenModeOption,
    v: mode.optionValue,
  );
}
