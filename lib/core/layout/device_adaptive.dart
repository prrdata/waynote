import 'dart:ui';
import 'package:material_ui/material_ui.dart';

/// Detects hinge-aware dual-pane layouts (iPhone Duo 7.6" unfolded) vs
/// single-column phones (iPhone Duo 5.4" cover, iPhone 17 Pro Max, Galaxy S26 Ultra).
class AdaptiveLayout {
  static bool useDualPane(BuildContext context) {
    final mq = MediaQuery.of(context);
    final hasFold = mq.displayFeatures.any(
      (f) => f.type == DisplayFeatureType.hinge || f.type == DisplayFeatureType.fold,
    );
    return hasFold || mq.size.width >= 660;
  }

  static double? hingeGap(BuildContext context) {
    for (final f in MediaQuery.of(context).displayFeatures) {
      if (f.type == DisplayFeatureType.hinge || f.type == DisplayFeatureType.fold) {
        return f.bounds.width.clamp(8.0, 28.0);
      }
    }
    return null;
  }
}
