import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Side on which iOS stacks the status bar vertically (iPhone Duo).
///
/// Seen from Flutter, the bar is a safe-area inset on exactly one side with no
/// top inset. Other iPhones have a top inset in portrait and insets on both
/// sides in landscape, so the shape alone identifies it. Deliberately not
/// based on the device model: the bar comes and goes as the phone is folded
/// and rotated.
enum VerticalBarEdge {
  left,
  right;

  static VerticalBarEdge? of(BuildContext context) =>
      fromPadding(MediaQuery.viewPaddingOf(context));

  @visibleForTesting
  static VerticalBarEdge? fromPadding(EdgeInsets padding) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return null;
    if (padding.top > 0) return null;
    return switch ((padding.left > 0, padding.right > 0)) {
      (true, false) => VerticalBarEdge.left,
      (false, true) => VerticalBarEdge.right,
      _ => null,
    };
  }
}

/// Content width from which lists switch to two columns.
const double kTwoColumnMinWidth = 600;

/// Keeps form-like pages readable on wide displays by centring them.
class MaxWidthBox extends StatelessWidget {
  const MaxWidthBox({super.key, this.maxWidth = 640, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
