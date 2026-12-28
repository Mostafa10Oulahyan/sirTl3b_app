import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/env/env.dart';
import '../core/location/location_service_stub.dart';
import '../core/theme/tokens.dart';
import 'maptiler_map.dart';
import 'ui_charts.dart';

/// Native iOS & Android MapTiler Cloud map widget (pure Flutter XYZ tiles,
/// zero extra native SDK / CocoaPods build risk).
///
/// - Renders live MapTiler Streets `@2x` tiles using [Env.maptilerApiKey] with
///   pan, zoom, pinch-to-zoom, accurate Web Mercator marker placement, and tap-to-pin.
/// - Automatically falls back to the offline [MiniMap] schematic in `APP_ENV=test`
///   or when `MAPTILER_API_KEY` is empty.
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
  return _NativeMapTilerView(
    centerLat: centerLat,
    centerLng: centerLng,
    zoom: zoom,
    markers: markers,
    interactive: interactive,
    showControls: showControls,
    controller: controller,
    onMarkerTap: onMarkerTap,
    onMapTap: onMapTap,
    onLocationResult: onLocationResult,
  );
}

class _NativeMapTilerView extends StatefulWidget {
  const _NativeMapTilerView({
    required this.centerLat,
    required this.centerLng,
    required this.zoom,
    required this.markers,
    required this.interactive,
    required this.showControls,
    this.controller,
    this.onMarkerTap,
    this.onMapTap,
    this.onLocationResult,
  });

  final double centerLat;
  final double centerLng;
  final double zoom;
  final List<MapTilerMarker> markers;
  final bool interactive;
  final bool showControls;
  final MapTilerMapController? controller;
  final ValueChanged<String>? onMarkerTap;
  final void Function(double lat, double lng)? onMapTap;
  final void Function(bool ok, double? lat, double? lng, String? error)?
      onLocationResult;

  @override
  State<_NativeMapTilerView> createState() => _NativeMapTilerViewState();
}

class _NativeMapTilerViewState extends State<_NativeMapTilerView> {
  static const double _tileSize = 256.0;
  static const double _minZoom = 4.0;
  static const double _maxZoom = 18.0;

  late double _lat;
  late double _lng;
  late double _zoom;
  double _scaleStartZoom = 12.0;

  /// `0` = MapTiler Streets (when configured), `1` = CARTO Voyager @2x, `2` = OpenStreetMap.
  /// Automatically falls back from MapTiler -> CARTO -> OSM if a MapTiler key is
  /// HTTP-referrer restricted on mobile (HTTP 403) so the map ALWAYS renders!
  late int _tileProvider;

  bool get _useLiveTiles => Env.appEnv != 'test';

  @override
  void initState() {
    super.initState();
    _lat = widget.centerLat;
    _lng = widget.centerLng;
    _zoom = widget.zoom.clamp(_minZoom, _maxZoom);
    _tileProvider = Env.hasMapTilerConfig ? 0 : 1;
    _attachController();
  }

  @override
  void didUpdateWidget(covariant _NativeMapTilerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach();
      _attachController();
    }
    if ((oldWidget.centerLat - widget.centerLat).abs() > 1e-6 ||
        (oldWidget.centerLng - widget.centerLng).abs() > 1e-6) {
      _lat = widget.centerLat;
      _lng = widget.centerLng;
    }
    if ((oldWidget.zoom - widget.zoom).abs() > 1e-3) {
      _zoom = widget.zoom.clamp(_minZoom, _maxZoom);
    }
  }

  @override
  void dispose() {
    widget.controller?.detach();
    super.dispose();
  }

  void _attachController() {
    widget.controller?.attach(
      onLocateMe: _requestLocation,
      onMoveTo: (lat, lng, zoom) {
        if (!mounted) return;
        setState(() {
          _lat = lat.clamp(-85.0, 85.0);
          _lng = lng.clamp(-180.0, 180.0);
          if (zoom != null) _zoom = zoom.clamp(_minZoom, _maxZoom);
        });
      },
    );
  }

  Future<void> _requestLocation() async {
    final res = await getPlatformCurrentPosition();
    if (!mounted) return;
    if (res != null && res.ok && res.lat != null && res.lng != null) {
      setState(() {
        _lat = res.lat!.clamp(-85.0, 85.0);
        _lng = res.lng!.clamp(-180.0, 180.0);
        if (_zoom < 13.5) _zoom = 13.5;
      });
      widget.onLocationResult?.call(true, res.lat, res.lng, null);
    } else {
      widget.onLocationResult?.call(
        false,
        null,
        null,
        res?.error ?? 'Unable to detect your current location.',
      );
    }
  }

  // ── Web Mercator projection helpers ────────────────────────────────────────
  double _worldSize(double z) => _tileSize * math.pow(2.0, z);

  Offset _latLngToWorld(double lat, double lng, double z) {
    final clampedLat = lat.clamp(-85.05112878, 85.05112878);
    final sinLat = math.sin(clampedLat * math.pi / 180.0);
    final size = _worldSize(z);
    final x = ((lng + 180.0) / 360.0) * size;
    final y = (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) *
        size;
    return Offset(x, y);
  }

  (double, double) _worldToLatLng(double x, double y, double z) {
    final size = _worldSize(z);
    final lng = (x / size) * 360.0 - 180.0;
    final n = math.pi - (2.0 * math.pi * y) / size;
    final lat = 180.0 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
    return (lat.clamp(-85.05, 85.05), lng.clamp(-180.0, 180.0));
  }

  void _zoomBy(double delta) {
    setState(() {
      _zoom = (_zoom + delta).clamp(_minZoom, _maxZoom);
    });
  }

  String _tileUrl(int provider, int z, int x, int y) {
    if (provider == 0 && Env.hasMapTilerConfig) {
      final key = Uri.encodeQueryComponent(Env.maptilerApiKey);
      return 'https://api.maptiler.com/maps/streets-v2/256/$z/$x/$y@2x.png?key=$key';
    }
    if (provider == 1) {
      const subs = ['a', 'b', 'c', 'd'];
      final sub = subs[(x + y).abs() % subs.length];
      return 'https://$sub.basemaps.cartocdn.com/rastertiles/voyager/$z/$x/$y@2x.png';
    }
    return 'https://tile.openstreetmap.org/$z/$x/$y.png';
  }

  void _promoteFallbackProvider(int failedProvider) {
    if (!mounted || _tileProvider != failedProvider || failedProvider >= 2) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tileProvider != failedProvider) return;
      setState(() => _tileProvider = failedProvider + 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: LayoutBuilder(
        builder: (_, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final centerWorld = _latLngToWorld(_lat, _lng, _zoom);
          final halfW = width / 2;
          final halfH = height / 2;

          final tileWidgets = <Widget>[];
          if (_useLiveTiles && width > 0 && height > 0) {
            final intZoom = _zoom.floor().clamp(0, 18);
            final scaleFactor = math.pow(2.0, _zoom - intZoom).toDouble();
            final scaledTile = _tileSize * scaleFactor;
            final maxTile = 1 << intZoom;

            final minX = ((centerWorld.dx - halfW) / scaledTile).floor() - 1;
            final maxX = ((centerWorld.dx + halfW) / scaledTile).ceil() + 1;
            final minY =
                (((centerWorld.dy - halfH) / scaledTile).floor() - 1)
                    .clamp(0, maxTile - 1);
            final maxY =
                (((centerWorld.dy + halfH) / scaledTile).ceil() + 1)
                    .clamp(0, maxTile - 1);

            for (int ty = minY; ty <= maxY; ty++) {
              for (int tx = minX; tx <= maxX; tx++) {
                final wrappedX = ((tx % maxTile) + maxTile) % maxTile;
                final left = tx * scaledTile - (centerWorld.dx - halfW);
                final top = ty * scaledTile - (centerWorld.dy - halfH);
                final provider = _tileProvider;
                tileWidgets.add(
                  Positioned(
                    key: ValueKey('tile_${provider}_${intZoom}_${wrappedX}_$ty'),
                    left: left,
                    top: top,
                    width: scaledTile + 0.5,
                    height: scaledTile + 0.5,
                    child: Image.network(
                      _tileUrl(provider, intZoom, wrappedX, ty),
                      headers: const {'User-Agent': 'SIRTL3B/1.0 (Flutter)'},
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (_, _, _) {
                        _promoteFallbackProvider(provider);
                        if (provider < 2) {
                          return Image.network(
                            _tileUrl(provider + 1, intZoom, wrappedX, ty),
                            headers: const {'User-Agent': 'SIRTL3B/1.0 (Flutter)'},
                            fit: BoxFit.fill,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => Container(
                              color: AppColors.mapBg,
                            ),
                          );
                        }
                        return Container(color: AppColors.mapBg);
                      },
                    ),
                  ),
                );
              }
            }
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: widget.onMapTap == null
                ? null
                : (details) {
                    final worldX =
                        centerWorld.dx + (details.localPosition.dx - halfW);
                    final worldY =
                        centerWorld.dy + (details.localPosition.dy - halfH);
                    final (pickedLat, pickedLng) =
                        _worldToLatLng(worldX, worldY, _zoom);
                    widget.onMapTap!(pickedLat, pickedLng);
                  },
            onScaleStart: widget.interactive
                ? (_) {
                    _scaleStartZoom = _zoom;
                  }
                : null,
            onScaleUpdate: widget.interactive
                ? (details) {
                    setState(() {
                      if ((details.scale - 1.0).abs() > 0.01) {
                        _zoom = (_scaleStartZoom +
                                (math.log(details.scale) / math.ln2))
                            .clamp(_minZoom, _maxZoom);
                      }
                      final cw = _latLngToWorld(_lat, _lng, _zoom);
                      final nextX = cw.dx - details.focalPointDelta.dx;
                      final nextY = cw.dy - details.focalPointDelta.dy;
                      final (newLat, newLng) =
                          _worldToLatLng(nextX, nextY, _zoom);
                      _lat = newLat;
                      _lng = newLng;
                    });
                  }
                : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_useLiveTiles)
                  Container(color: AppColors.mapBg)
                else
                  const MiniMap(pins: []),

                ...tileWidgets,

                // Subtle nocturnal tint so lime markers & dark SIR TL3B UI pop
                if (_useLiveTiles)
                  IgnorePointer(
                    child: Container(
                      color: AppColors.bg.withValues(alpha: 0.14),
                    ),
                  ),

                // Markers positioned using exact Web Mercator coordinates
                for (final m in widget.markers)
                  Builder(
                    builder: (_) {
                      final mw = _latLngToWorld(m.lat, m.lng, _zoom);
                      final sx = mw.dx - centerWorld.dx + halfW;
                      final sy = mw.dy - centerWorld.dy + halfH;
                      if (sx < -60 ||
                          sx > width + 60 ||
                          sy < -40 ||
                          sy > height + 40) {
                        return const SizedBox.shrink();
                      }
                      return Positioned(
                        left: sx - (m.isPin ? 12 : 34),
                        top: sy - (m.isPin ? 12 : 16),
                        child: GestureDetector(
                          onTap: () => widget.onMarkerTap?.call(m.id),
                          child: m.isPin
                              ? Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: AppColors.lime,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.ink,
                                      width: 3,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black54,
                                        blurRadius: 8,
                                        offset: Offset(0, 3),
                                      ),
                                    ],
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
                                      color: m.selected
                                          ? AppColors.lime
                                          : AppColors.fg,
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
                      );
                    },
                  ),

                // Zoom controls on native mobile
                if (widget.interactive && widget.showControls && _useLiveTiles)
                  Positioned(
                    right: 12,
                    bottom: 42,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MapZoomButton(
                          icon: Icons.add,
                          onTap: () => _zoomBy(1.0),
                        ),
                        const SizedBox(height: 6),
                        _MapZoomButton(
                          icon: Icons.remove,
                          onTap: () => _zoomBy(-1.0),
                        ),
                      ],
                    ),
                  ),

                // Required MapTiler / OSM attribution
                if (_useLiveTiles)
                  Positioned(
                    left: 8,
                    bottom: 6,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.bg.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _tileProvider == 0
                              ? '© MapTiler © OpenStreetMap'
                              : _tileProvider == 1
                                  ? '© OpenStreetMap © CARTO'
                                  : '© OpenStreetMap contributors',
                          style: const TextStyle(
                            fontSize: 9,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MapZoomButton extends StatelessWidget {
  const _MapZoomButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bg.withValues(alpha: 0.85),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 18, color: AppColors.fg),
        ),
      ),
    );
  }
}
