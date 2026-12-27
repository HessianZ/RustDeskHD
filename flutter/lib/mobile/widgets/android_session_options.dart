import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';

class AndroidSessionOptions extends StatelessWidget {
  final List<Widget> keyboard, screen, quality, codecs, general, displays;
  final VoidCallback close;

  const AndroidSessionOptions({
    super.key,
    required this.keyboard,
    required this.screen,
    required this.quality,
    required this.codecs,
    required this.general,
    required this.displays,
    required this.close,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final size = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    final landscape =
        size.width - insets.horizontal > size.height - insets.vertical;

    final margin = theme.dialogTheme.insetPadding?.horizontal ?? 80;
    final available = size.width -
        insets.horizontal -
        margin -
        MyTheme.dialogContentPadding().horizontal;
    final width = available.clamp(0, 1100) / (scale < 1 ? 1 : scale);
    // Keep the same width budget per column at both landscape breakpoints.
    const columnWidth = 285;
    final columns = !landscape
        ? 1
        : width >= 3 * columnWidth
            ? 3
            : width >= 2 * columnWidth
                ? 2
                : 1;
    final compact = columns == 3 && size.height - insets.vertical < 680;

    Widget group(IconData icon, String title, List<Widget> items) {
      return Container(
        margin: compact ? EdgeInsets.zero : const EdgeInsets.only(bottom: 12),
        padding: compact
            ? const EdgeInsets.fromLTRB(10, 4, 10, 2)
            : const EdgeInsets.fromLTRB(12, 10, 12, 6),
        decoration: BoxDecoration(
          color: colors.onSurface
              .withOpacity(theme.brightness == Brightness.dark ? .06 : .035),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(icon, size: 18, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
                child: Text(translate(title),
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600))),
          ]),
          if (!compact) const SizedBox(height: 4),
          ...items,
        ]),
      );
    }

    final controls = [
      if (keyboard.isNotEmpty)
        group(Icons.keyboard_outlined, 'Keyboard', keyboard),
      group(Icons.devices_outlined, 'Screen mode', screen),
    ];
    final connection = [
      if (displays.isNotEmpty)
        group(Icons.monitor, 'Connection', [
          ...displays,
          // The connection caption has no built-in ListTile padding.
          if (compact) const SizedBox(height: 10),
        ]),
    ];
    final video = [
      group(Icons.image_outlined, 'Image Quality', quality),
      if (codecs.isNotEmpty) group(Icons.movie_outlined, 'Codec', codecs),
    ];
    final options = [
      if (general.isNotEmpty) group(Icons.tune, 'General', general),
    ];
    final groups = switch (columns) {
      3 => [
          [...controls, ...connection],
          video,
          options
        ],
      2 => [
          [...controls, ...options],
          [...video, ...connection]
        ],
      _ => [
          [...controls, ...options, ...video, ...connection]
        ],
    };
    return ListTileTheme(
      data: theme.listTileTheme.copyWith(
          contentPadding: EdgeInsets.zero, dense: true, horizontalTitleGap: 8),
      child: SizedBox(
        width: landscape ? 1100 : 500,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
                child: Text(translate('Display Settings'),
                    style: theme.textTheme.titleLarge)),
            CloseButton(onPressed: close),
          ]),
          if (!compact) const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < columns; i++) ...[
              if (i > 0) SizedBox(width: compact ? 10 : 14),
              Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var j = 0; j < groups[i].length; j++) ...[
                  if (compact && j > 0) const SizedBox(height: 8),
                  groups[i][j],
                ],
              ])),
            ],
          ]),
        ]),
      ),
    );
  }
}
