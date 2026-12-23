import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Tactile press wrapper with damped spring feel and Reduced Motion respect.
class TactilePressable extends StatefulWidget {
  const TactilePressable({
    super.key,
    required this.child,
    required this.onTap,
    this.haptic = true,
    this.semanticLabel,
    this.semanticHint,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool haptic;
  final String? semanticLabel;
  final String? semanticHint;

  @override
  State<TactilePressable> createState() => _TactilePressableState();
}

class _TactilePressableState extends State<TactilePressable> {
  bool _down = false;

  void _setDown(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.of(context).disableAnimations;
    final scale = (!reducedMotion && _down) ? 0.97 : 1.0;

    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _setDown(true),
        onTapCancel: () => _setDown(false),
        onTapUp: (_) => _setDown(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) {
                  HapticFeedback.lightImpact();
                }
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: scale,
          duration: Duration(milliseconds: reducedMotion ? 80 : 180),
          curve: reducedMotion ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}
