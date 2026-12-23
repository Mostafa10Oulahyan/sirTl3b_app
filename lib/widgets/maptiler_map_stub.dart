import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import 'maptiler_map.dart';
import 'ui_charts.dart';

/// Non-Web fallback implementation (VM tests & native pre-Phase-2 build).
/// Preserves marker positions, selection callbacks, and SIR TL3B visual styling
/// without requiring WebGL/DOM.
Widget buildPlatformMapTilerView({
  required double centerLat,
  required double centerLng,
  required double zoom,
  required List<MapTilerMarker> markers,
  required bool interactive,
  required bool showControls,
  MapTilerMapController? controller,
  ValueChanged<String>? onMarkerTap,
  void Function(double lat, double lng)? onMapTap,
  void Function(bool ok, double? lat, double? lng, String? error)?
      onLocationResult,
}) {
  return _NativeFallbackMapView(
    centerLat: centerLat,
    centerLng: centerLng,
    markers: markers,
    onMarkerTap: onMarkerTap,
    onMapTap: onMapTap,
  );
}

class _NativeFallbackMapView extends StatelessWidget {
  const _NativeFallbackMapView({
    required this.centerLat,
    required this.centerLng,
    required this.markers,
    this.onMarkerTap,
    this.onMapTap,
  });

  final double centerLat;
  final double centerLng;
  final List<MapTilerMarker> markers;
  final ValueChanged<String>? onMarkerTap;
  final void Function(double lat, double lng)? onMapTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: onMapTap == null
            ? null
            : (details) {
                final dx = (details.localPosition.dx / c.maxWidth) - 0.5;
                final dy = 0.5 - (details.localPosition.dy / c.maxHeight);
                final pickedLng = centerLng + (dx / 6.0);
                final pickedLat = centerLat + (dy / 6.0);
                onMapTap!(pickedLat, pickedLng);
              },
        child: Stack(
        fit: StackFit.expand,
        children: [
          const MiniMap(pins: []),
          for (final m in markers)
            Positioned(
              left: (c.maxWidth *
                      ((0.5 + (m.lng - centerLng) * 6.0).clamp(0.08, 0.92))) -
                  (m.isPin ? 10 : 32),
              top: (c.maxHeight *
                      ((0.5 - (m.lat - centerLat) * 6.0).clamp(0.10, 0.88))) -
                  (m.isPin ? 10 : 14),
              child: GestureDetector(
                onTap: () => onMarkerTap?.call(m.id),
                child: m.isPin
                    ? Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.ink, width: 3),
                        ),
                      )
                    : AnimatedScale(
                        duration: const Duration(milliseconds: 160),
                        scale: m.selected ? 1.1 : 1.0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: m.selected ? AppColors.lime : AppColors.fg,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black45,
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Text(
                            m.label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
      ),
    );
  }
}
