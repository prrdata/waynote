import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import '../data/remote/live_photo_service.dart';
import 'soft_landmark_hero.dart';

/// Displays real, live-fetched open-licensed Wikimedia photography when online,
/// with graceful cross-fade over Waynote's soft-3D architectural art when offline.
class LivePlacePhoto extends StatefulWidget {
  const LivePlacePhoto({
    super.key,
    required this.photoUrl,
    required this.fallbackLandmarkKey,
    required this.accent,
    this.height = 196,
    this.showCredit = false,
    this.borderRadius,
  });

  final String? photoUrl;
  final String fallbackLandmarkKey;
  final Color accent;
  final double height;
  final bool showCredit;
  final BorderRadius? borderRadius;

  @override
  State<LivePlacePhoto> createState() => _LivePlacePhotoState();
}

class _LivePlacePhotoState extends State<LivePlacePhoto> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LivePlacePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl) {
      _bytes = null;
      _load();
    }
  }

  void _load() {
    final url = widget.photoUrl;
    if (url == null || url.isEmpty) return;
    final cached = LivePhotoService.instance.cached(url);
    if (cached != null) {
      _bytes = cached;
      return;
    }
    LivePhotoService.instance.fetch(url).then((data) {
      if (!mounted || widget.photoUrl != url || data == null) return;
      setState(() => _bytes = data);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.of(context).disableAnimations;
    final child = SizedBox(
      width: double.infinity,
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SoftLandmarkHero(
            landmarkKey: widget.fallbackLandmarkKey,
            accent: widget.accent,
            height: widget.height,
          ),
          AnimatedOpacity(
            opacity: _bytes != null ? 1.0 : 0.0,
            duration: Duration(milliseconds: reducedMotion ? 80 : 420),
            curve: Curves.easeOut,
            child: _bytes == null
                ? const SizedBox.shrink()
                : Image.memory(
                    _bytes!,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
          ),
          if (widget.showCredit && _bytes != null)
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Live · Wikimedia',
                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500),
                ),
              ),
            ),
        ],
      ),
    );

    if (widget.borderRadius != null) {
      return ClipRRect(borderRadius: widget.borderRadius!, child: child);
    }
    return child;
  }
}
