import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Caps the app's content column on wide screens (desktop browsers,
/// tablets) and centers it, so screens such as the coach chat do not
/// stretch edge to edge with huge empty space. It wraps the whole router
/// output, so every screen, dialog and bottom sheet (all of which live in
/// the Navigator's overlay below it) shares the same column.
///
/// On a phone (narrower than [maxWidth]) the child gets exactly the
/// constraints it had before. The structure is the same at every width,
/// so resizing or rotating across the threshold does not reset state.
class MaxContentWidth extends StatelessWidget {
  const MaxContentWidth({super.key, required this.child});

  /// Within the 560-640 range the product asked for.
  static const double maxWidth = 640;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppTheme.screenBackground,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(constraints.maxWidth, maxWidth);
          final media = MediaQuery.of(context);
          return Center(
            child: SizedBox(
              width: width,
              height: constraints.maxHeight,
              // Widgets that read MediaQuery.size must see the column, not
              // the whole window.
              child: MediaQuery(
                data: media.copyWith(size: Size(width, media.size.height)),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}
