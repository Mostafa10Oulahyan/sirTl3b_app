import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/env/env.dart';
import '../core/location/location_service_stub.dart';
import '../core/theme/tokens.dart';
import 'maptiler_map.dart';
import 'ui_charts.dart';

enum _MapLayerMode { hybrid, street }

/// Native iOS & Android Google Maps-style interactive map widget (pure Flutter
/// XYZ tile rendering — zero extra native SDK / CocoaPods build risk).
///
/// - Defaults to **Google Maps Hybrid** view (Esri Satellite Imagery + Roads +
///   City/Neighborhood Place Labels) with a 1-tap floating layer switcher to
///   toggle **Street** view (Esri World Street Map / OpenStreetMap fallback).
/// - Features Google Maps-inspired teardrop pins, tailed price callout chips,
///   pulsing blue GPS indicator, 44dp accessible floating zoom pill, and
///   pinch-to-zoom / pan / tap-to-pin interactions.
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
  static const Map<String, String> _tileHeaders = {
    'User-Agent': 'SIRTL3B/1.0 (Flutter)',
  };

  late double _lat;
  late double _lng;
  late double _zoom;
  double _scaleStartZoom = 12.0;

  /// Default to Google Maps Hybrid (Satellite imagery + roads + place labels).
  _MapLayerMode _layerMode = _MapLayerMode.hybrid;

  /// Street mode fallback index: `0` = Esri World Street Map, `1` = OSM, `2` = OSM HOT.
  int _streetProvider = 0;

  /// User GPS location dot once located.
  double? _userLat;
  double? _userLng;
  bool _locating = false;

  bool get _useLiveTiles => Env.appEnv != 'test';

  @override
  void initState() {
    super.initState();
    _lat = widget.centerLat;
    _lng = widget.centerLng;
    _zoom = widget.zoom.clamp(_minZoom, _maxZoom);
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
    if (_locating) return;
    setState(() => _locating = true);
    final res = await getPlatformCurrentPosition();
    if (!mounted) return;
    setState(() => _locating = false);
    if (res != null && res.ok && res.lat != null && res.lng != null) {
      setState(() {
        _userLat = res.lat!.clamp(-85.0, 85.0);
        _userLng = res.lng!.clamp(-180.0, 180.0);
        _lat = _userLat!;
        _lng = _userLng!;
        if (_zoom < 14.0) _zoom = 14.0;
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

  void _toggleLayerMode() {
    setState(() {
      _layerMode = _layerMode == _MapLayerMode.hybrid
          ? _MapLayerMode.street
          : _MapLayerMode.hybrid;
    });
  }

  String _streetTileUrl(int provider, int z, int x, int y) {
    if (provider == 0) {
      return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/$z/$y/$x';
    }
    if (provider == 1) {
      return 'https://tile.openstreetmap.org/$z/$x/$y.png';
    }
    const subs = ['a', 'b', 'c'];
    final sub = subs[(x + y).abs() % subs.length];
    return 'https://$sub.tile.openstreetmap.fr/hot/$z/$x/$y.png';
  }

  String _satelliteBaseUrl(int z, int x, int y) =>
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/$z/$y/$x';

  String _roadsOverlayUrl(int z, int x, int y) =>
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/$z/$y/$x';

  String _placesOverlayUrl(int z, int x, int y) =>
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/$z/$y/$x';

  void _promoteStreetFallback(int failedProvider) {
    if (!mounted || _streetProvider != failedProvider || failedProvider >= 2) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _streetProvider != failedProvider) return;
      setState(() => _streetProvider = failedProvider + 1);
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

          final baseTiles = <Widget>[];
          final roadTiles = <Widget>[];
          final labelTiles = <Widget>[];

          if (_useLiveTiles && width > 0 && height > 0) {
            final intZoom = _zoom.floor().clamp(0, 18);
            final scaleFactor = math.pow(2.0, _zoom - intZoom).toDouble();
            final scaledTile = _tileSize * scaleFactor;
            final maxTile = 1 << intZoom;

            final minX = ((centerWorld.dx - halfW) / scaledTile).floor() - 1;
            final maxX = ((centerWorld.dx + halfW) / scaledTile).ceil() + 1;
            final minY = (((centerWorld.dy - halfH) / scaledTile).floor() - 1)
                .clamp(0, maxTile - 1);
            final maxY = (((centerWorld.dy + halfH) / scaledTile).ceil() + 1)
                .clamp(0, maxTile - 1);

            final isHybrid = _layerMode == _MapLayerMode.hybrid;

            for (int ty = minY; ty <= maxY; ty++) {
              for (int tx = minX; tx <= maxX; tx++) {
                final wrappedX = ((tx % maxTile) + maxTile) % maxTile;
                final left = tx * scaledTile - (centerWorld.dx - halfW);
                final top = ty * scaledTile - (centerWorld.dy - halfH);

                if (isHybrid) {
                  baseTiles.add(
                    Positioned(
                      key: ValueKey('sat_${intZoom}_${wrappedX}_$ty'),
                      left: left,
                      top: top,
                      width: scaledTile + 0.5,
                      height: scaledTile + 0.5,
                      child: Image.network(
                        _satelliteBaseUrl(intZoom, wrappedX, ty),
                        headers: _tileHeaders,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => Image.network(
                          _streetTileUrl(1, intZoom, wrappedX, ty),
                          headers: _tileHeaders,
                          fit: BoxFit.fill,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) =>
                              Container(color: AppColors.mapBg),
                        ),
                      ),
                    ),
                  );
                  roadTiles.add(
                    Positioned(
                      key: ValueKey('roads_${intZoom}_${wrappedX}_$ty'),
                      left: left,
                      top: top,
                      width: scaledTile + 0.5,
                      height: scaledTile + 0.5,
                      child: Image.network(
                        _roadsOverlayUrl(intZoom, wrappedX, ty),
                        headers: _tileHeaders,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  );
                  labelTiles.add(
                    Positioned(
                      key: ValueKey('labels_${intZoom}_${wrappedX}_$ty'),
                      left: left,
                      top: top,
                      width: scaledTile + 0.5,
                      height: scaledTile + 0.5,
                      child: Image.network(
                        _placesOverlayUrl(intZoom, wrappedX, ty),
                        headers: _tileHeaders,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  );
                } else {
                  final provider = _streetProvider;
                  baseTiles.add(
                    Positioned(
                      key: ValueKey('str_${provider}_${intZoom}_${wrappedX}_$ty'),
                      left: left,
                      top: top,
                      width: scaledTile + 0.5,
                      height: scaledTile + 0.5,
                      child: Image.network(
                        _streetTileUrl(provider, intZoom, wrappedX, ty),
                        headers: _tileHeaders,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) {
                          _promoteStreetFallback(provider);
                          if (provider < 2) {
                            return Image.network(
                              _streetTileUrl(provider + 1, intZoom, wrappedX, ty),
                              headers: _tileHeaders,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) =>
                                  Container(color: AppColors.mapBg),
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
          }

          Offset? userDotPos;
          if (_userLat != null && _userLng != null) {
            final uw = _latLngToWorld(_userLat!, _userLng!, _zoom);
            final ux = uw.dx - centerWorld.dx + halfW;
            final uy = uw.dy - centerWorld.dy + halfH;
            if (ux >= -24 && ux <= width + 24 && uy >= -24 && uy <= height + 24) {
              userDotPos = Offset(ux, uy);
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

                ...baseTiles,
                ...roadTiles,
                ...labelTiles,

                // Subtle top/bottom edge vignette for Google Maps-like depth & chrome legibility
                if (_useLiveTiles)
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.14, 0.86, 1.0],
                          colors: [
                            Colors.black.withValues(alpha: 0.22),
                            Colors.transparent,
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.26),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Google Maps-style blue pulsing user GPS dot
                if (userDotPos != null)
                  Positioned(
                    left: userDotPos.dx - 16,
                    top: userDotPos.dy - 16,
                    child: const IgnorePointer(child: _UserGpsDot()),
                  ),

                // Google Maps-style teardrop pins & price callout bubbles
                for (final m in widget.markers)
                  Builder(
                    builder: (_) {
                      final mw = _latLngToWorld(m.lat, m.lng, _zoom);
                      final sx = mw.dx - centerWorld.dx + halfW;
                      final sy = mw.dy - centerWorld.dy + halfH;
                      if (sx < -70 ||
                          sx > width + 70 ||
                          sy < -56 ||
                          sy > height + 56) {
                        return const SizedBox.shrink();
                      }
                      if (m.isPin) {
                        return Positioned(
                          left: sx - 20,
                          top: sy - 42,
                          child: GestureDetector(
                            onTap: () => widget.onMarkerTap?.call(m.id),
                            child: const _GooglePinMarker(),
                          ),
                        );
                      }
                      return Positioned(
                        left: sx - 42,
                        top: sy - 38,
                        child: GestureDetector(
                          onTap: () => widget.onMarkerTap?.call(m.id),
                          child: _GooglePriceCallout(
                            label: m.label,
                            selected: m.selected,
                          ),
                        ),
                      );
                    },
                  ),

                // Top-right Google Maps floating Layers toggle (Satellite Hybrid <-> Streets)
                if (_useLiveTiles && width >= 180)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _MapLayerToggleChip(
                      isHybrid: _layerMode == _MapLayerMode.hybrid,
                      onTap: _toggleLayerMode,
                    ),
                  ),

                // Bottom-right Google Maps floating dock (GPS button + connected +/- Zoom pill)
                if (widget.interactive && widget.showControls && _useLiveTiles)
                  Positioned(
                    right: 10,
                    bottom: 14,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.onLocationResult != null ||
                            widget.controller != null) ...[
                          _MapFabCircle(
                            tooltip: 'My location',
                            active: _userLat != null,
                            loading: _locating,
                            icon: Icons.my_location_rounded,
                            onTap: _requestLocation,
                          ),
                          const SizedBox(height: 8),
                        ],
                        _MapZoomPill(
                          onZoomIn: () => _zoomBy(1.0),
                          onZoomOut: () => _zoomBy(-1.0),
                        ),
                      ],
                    ),
                  ),

                // Clean Google Maps-style subtle attribution pill
                if (_useLiveTiles)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A0E0B).withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Text(
                          _layerMode == _MapLayerMode.hybrid
                              ? 'Satellite · Esri'
                              : _streetProvider == 0
                                  ? 'Streets · Esri'
                                  : '© OpenStreetMap',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFD6DDD7),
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

/// Google Maps-inspired floating Layers switcher pill (`Satellite` / `Streets`).
class _MapLayerToggleChip extends StatelessWidget {
  const _MapLayerToggleChip({
    required this.isHybrid,
    required this.onTap,
  });

  final bool isHybrid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isHybrid ? 'Switch to street map' : 'Switch to satellite map',
      child: Material(
        color: const Color(0xFF101612).withValues(alpha: 0.90),
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: isHybrid
                ? AppColors.lime.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 38,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.layers_rounded,
                    size: 16,
                    color: isHybrid ? AppColors.lime : AppColors.fg,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isHybrid ? 'Satellite' : 'Streets',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isHybrid ? AppColors.lime : AppColors.fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular 44dp Google Maps-style floating action button (e.g., My Location).
class _MapFabCircle extends StatelessWidget {
  const _MapFabCircle({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.loading = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: const Color(0xFF101612).withValues(alpha: 0.92),
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.55),
          shape: CircleBorder(
            side: BorderSide(
              color: active
                  ? AppColors.sky.withValues(alpha: 0.65)
                  : Colors.white.withValues(alpha: 0.16),
            ),
          ),
          child: InkWell(
            onTap: loading ? null : onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.lime,
                        ),
                      )
                    : Icon(
                        icon,
                        size: 20,
                        color: active ? AppColors.sky : AppColors.fg,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Connected vertical Google Maps-style `+` / `−` floating zoom pill (44dp wide).
class _MapZoomPill extends StatelessWidget {
  const _MapZoomPill({
    required this.onZoomIn,
    required this.onZoomOut,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF101612).withValues(alpha: 0.92),
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: 'Zoom in',
            child: InkWell(
              onTap: onZoomIn,
              child: const SizedBox(
                width: 44,
                height: 42,
                child: Icon(Icons.add_rounded, size: 21, color: AppColors.fg),
              ),
            ),
          ),
          Container(
            width: 26,
            height: 1,
            color: Colors.white.withValues(alpha: 0.12),
          ),
          Semantics(
            button: true,
            label: 'Zoom out',
            child: InkWell(
              onTap: onZoomOut,
              child: const SizedBox(
                width: 44,
                height: 42,
                child:
                    Icon(Icons.remove_rounded, size: 21, color: AppColors.fg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Classic Google Maps blue location dot with soft translucent accuracy ring.
class _UserGpsDot extends StatelessWidget {
  const _UserGpsDot();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF38BDF8).withValues(alpha: 0.24),
              border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.55),
                width: 1,
              ),
            ),
          ),
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF2563EB),
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black45,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Google Maps-inspired teardrop location pin anchored precisely at its tip.
class _GooglePinMarker extends StatelessWidget {
  const _GooglePinMarker();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 46,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          // Soft ground shadow oval at the tip
          Positioned(
            bottom: 0,
            child: Container(
              width: 16,
              height: 6,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.lime.withValues(alpha: 0.35),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
          CustomPaint(
            size: const Size(34, 42),
            painter: _TeardropPinPainter(),
          ),
        ],
      ),
    );
  }
}

class _TeardropPinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final r = size.width * 0.42;
    final cy = r + 2;

    final path = Path()
      ..moveTo(cx, size.height - 2)
      ..cubicTo(
        cx - r * 0.85,
        size.height * 0.68,
        cx - r,
        cy + r * 0.45,
        cx - r,
        cy,
      )
      ..arcToPoint(
        Offset(cx + r, cy),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..cubicTo(
        cx + r,
        cy + r * 0.45,
        cx + r * 0.85,
        size.height * 0.68,
        cx,
        size.height - 2,
      )
      ..close();

    // Soft drop shadow
    canvas.drawShadow(path, Colors.black, 6, true);

    // Vibrant neon-lime fill
    final fill = Paint()
      ..color = AppColors.lime
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fill);

    // Crisp obsidian outer stroke for high contrast over satellite imagery
    final stroke = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawPath(path, stroke);

    // Crisp inner bullseye dot
    canvas.drawCircle(
      Offset(cx, cy),
      r * 0.38,
      Paint()..color = AppColors.ink,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Google Maps-inspired elevated price callout pill with downward pointer tail.
class _GooglePriceCallout extends StatelessWidget {
  const _GooglePriceCallout({
    required this.label,
    required this.selected,
  });

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppColors.lime : const Color(0xFF101612);
    final fg = selected ? AppColors.ink : AppColors.fg;
    final border = selected
        ? AppColors.ink
        : Colors.white.withValues(alpha: 0.22);

    return AnimatedScale(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      scale: selected ? 1.12 : 1.0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 68),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border, width: selected ? 2 : 1.2),
              boxShadow: [
                BoxShadow(
                  color: selected
                      ? AppColors.lime.withValues(alpha: 0.45)
                      : Colors.black.withValues(alpha: 0.55),
                  blurRadius: selected ? 12 : 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.sports_soccer_rounded,
                  size: 12,
                  color: selected ? AppColors.ink : AppColors.lime,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          CustomPaint(
            size: const Size(12, 6),
            painter: _CalloutTailPainter(color: bg, borderColor: border),
          ),
        ],
      ),
    );
  }
}

class _CalloutTailPainter extends CustomPainter {
  const _CalloutTailPainter({
    required this.color,
    required this.borderColor,
  });

  final Color color;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);

    final edge = Path()
      ..moveTo(0.5, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width - 0.5, 0);
    canvas.drawPath(
      edge,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _CalloutTailPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.borderColor != borderColor;
}
