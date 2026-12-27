import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';

/// The remote canvas keeps its full size while the bar folds into its handle.
class AndroidSessionToolbar extends StatefulWidget {
  const AndroidSessionToolbar({
    super.key,
    required this.ready,
    required this.expanded,
    required this.onToggle,
    required this.actions,
  });

  final bool ready;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget actions;

  @override
  State<AndroidSessionToolbar> createState() => _AndroidSessionToolbarState();
}

class _AndroidSessionToolbarState extends State<AndroidSessionToolbar>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _autoHide = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(AndroidSessionToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready != oldWidget.ready ||
        widget.expanded != oldWidget.expanded) {
      _schedule();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _schedule();

  void _schedule() {
    _timer?.cancel();
    if (!_autoHide ||
        !widget.ready ||
        !widget.expanded ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _timer = Timer(const Duration(seconds: 1), _toggle);
  }

  void _cancelAutoHide() {
    _timer?.cancel();
    _autoHide = false;
  }

  void _toggle() {
    _cancelAutoHide();
    widget.onToggle();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.ready) return const SizedBox.shrink();
    final padding = MediaQuery.paddingOf(context);
    final target = widget.expanded ? 0.0 : 1.0;
    return SizedBox(
      height: 64 + padding.bottom,
      child: LayoutBuilder(builder: (context, bounds) {
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: target, end: target),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 380),
          curve: Curves.easeInOutCubic,
          child: widget.actions,
          builder: (context, t, actions) {
            // Keep a 48 dp hit target around the 40 dp mini button.
            final right = padding.right + 16 * t;
            final bottom = padding.bottom + 16 * t;
            final bar = Rect.lerp(
              Rect.fromLTWH(0, 16, bounds.maxWidth, 48 + padding.bottom),
              Rect.fromLTWH(bounds.maxWidth - padding.right - 60, 4, 40, 40),
              t,
            )!;
            final fade = (1 - t * 2).clamp(0.0, 1.0);
            return Stack(children: [
              Positioned.fromRect(
                rect: bar,
                child: Listener(
                  onPointerDown: (_) => _cancelAutoHide(),
                  child: Material(
                    animationDuration: Duration.zero,
                    elevation: 10 - 4 * t,
                    color: MyTheme.accent,
                    borderRadius: BorderRadius.circular(20 * t),
                    clipBehavior: Clip.antiAlias,
                    child: fade == 0
                        ? null
                        : Padding(
                            padding: EdgeInsets.only(
                                left: padding.left,
                                right: padding.right + 48,
                                bottom: padding.bottom * (1 - t)),
                            child: IgnorePointer(
                              ignoring: t != 0,
                              child: Opacity(
                                opacity: fade,
                                child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: actions),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              Positioned(
                right: right,
                bottom: bottom,
                child: Material(
                  type: MaterialType.transparency,
                  child: IconButton(
                    tooltip: translate(
                        widget.expanded ? 'Hide Toolbar' : 'Show Toolbar'),
                    color: Colors.white,
                    icon: Transform.rotate(
                        angle: math.pi * t,
                        child: const Icon(Icons.expand_more)),
                    onPressed: _toggle,
                  ),
                ),
              ),
            ]);
          },
        );
      }),
    );
  }
}
