import 'package:flutter/material.dart';

import 'maptiler_map_stub.dart'
    if (dart.library.js_interop) 'maptiler_map_web.dart';

/// Immutable marker rendered on [MapTilerMapView].
@immutable
class MapTilerMarker {
  const MapTilerMarker({
    required this.id,
    required this.lat,
    required this.lng,
    this.label = '',
    this.selected = false,
    this.isPin = false,
  });

  final String id;
  final double lat;
  final double lng;
  final String label;
  final bool selected;
  final bool isPin;
}

/// Optional controller allowing parent widgets (e.g. recenter / GPS button)
/// to trigger camera movements or browser geolocation on [MapTilerMapView].
class MapTilerMapController {
  VoidCallback? _onLocateMe;
  void Function(double lat, double lng, double? zoom)? _onMoveTo;

  void attach({
    VoidCallback? onLocateMe,
    void Function(double lat, double lng, double? zoom)? onMoveTo,
  }) {
    _onLocateMe = onLocateMe;
    _onMoveTo = onMoveTo;
  }

  void detach() {
    _onLocateMe = null;
    _onMoveTo = null;
  }

  void requestUserLocation() => _onLocateMe?.call();

  void moveTo(double lat, double lng, {double? zoom}) =>
      _onMoveTo?.call(lat, lng, zoom);
}

/// Cross-platform MapTiler Cloud + MapLibre map widget.
///
/// - **Flutter Web:** Renders real MapTiler Streets v4 vector tiles via
///   MapLibre GL JS v4 (`web/maptiler_bridge.js` + `HtmlElementView`).
/// - **Android / iOS / VM tests:** Renders the compatible non-DOM fallback
///   preserving markers, selection, and coordinates cleanly.
class MapTilerMapView extends StatelessWidget {
  const MapTilerMapView({
    super.key,
    required this.centerLat,
    required this.centerLng,
    this.zoom = 12.2,
    this.markers = const <MapTilerMarker>[],
    this.interactive = true,
    this.showControls = true,
    this.height,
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
  final double? height;
  final MapTilerMapController? controller;
  final ValueChanged<String>? onMarkerTap;
  final void Function(double lat, double lng)? onMapTap;
  final void Function(bool ok, double? lat, double? lng, String? error)?
      onLocationResult;

  @override
  Widget build(BuildContext context) {
    final child = buildPlatformMapTilerView(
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

    if (height != null) {
      return SizedBox(height: height, width: double.infinity, child: child);
    }
    return child;
  }
}
