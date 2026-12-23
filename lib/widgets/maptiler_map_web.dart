import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:web/web.dart' as web;

import '../core/env/env.dart';
import '../core/theme/tokens.dart';
import 'maptiler_map.dart';

@JS('sirtl3bMap.create')
external bool _jsMapCreate(
  String containerId,
  String configJson,
  JSFunction onSelect,
  JSFunction onStatus,
  JSFunction? onMapTap,
);

@JS('sirtl3bMap.update')
external bool _jsMapUpdate(String containerId, String configJson);

@JS('sirtl3bMap.requestUserLocation')
external void _jsMapRequestLocation(
  String containerId,
  JSFunction onLocation,
);

@JS('sirtl3bMap.destroy')
external void _jsMapDestroy(String containerId);

int _webMapViewSeq = 0;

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
  return _WebMapTilerView(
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

class _WebMapTilerView extends StatefulWidget {
  const _WebMapTilerView({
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
  State<_WebMapTilerView> createState() => _WebMapTilerViewState();
}

class _WebMapTilerViewState extends State<_WebMapTilerView> {
  late final String _viewType;
  late final String _containerId;
  bool _loading = true;
  String? _error;
  bool _created = false;

  @override
  void initState() {
    super.initState();
    final seq = ++_webMapViewSeq;
    _containerId = 'sirtl3b-maptiler-$seq';
    _viewType = 'sirtl3b-maptiler-view-$seq';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final div = web.document.createElement('div') as web.HTMLDivElement;
      div.id = _containerId;
      div.style.width = '100%';
      div.style.height = '100%';
      div.style.position = 'relative';
      div.style.backgroundColor = '#0A0E0B';
      return div;
    });

    _attachController();
  }

  void _attachController() {
    widget.controller?.attach(
      onLocateMe: _requestLocation,
      onMoveTo: (lat, lng, zoom) {
        if (!_created) return;
        _jsMapUpdate(
          _containerId,
          _encodeConfig(
            lat: lat,
            lng: lng,
            zoom: zoom ?? widget.zoom,
            recenter: true,
          ),
        );
      },
    );
  }

  void _requestLocation() {
    if (!_created) return;
    _jsMapRequestLocation(
      _containerId,
      ((JSString raw) {
        if (!mounted) return;
        try {
          final map = jsonDecode(raw.toDart) as Map<String, dynamic>;
          final ok = map['ok'] == true;
          widget.onLocationResult?.call(
            ok,
            (map['lat'] as num?)?.toDouble(),
            (map['lng'] as num?)?.toDouble(),
            map['error']?.toString(),
          );
        } catch (_) {}
      }).toJS,
    );
  }

  String _encodeConfig({
    required double lat,
    required double lng,
    required double zoom,
    bool recenter = false,
  }) {
    return jsonEncode({
      'styleUrl': Env.maptilerStyleUrl,
      'lat': lat,
      'lng': lng,
      'zoom': zoom,
      'interactive': widget.interactive,
      'showControls': widget.showControls,
      'pickMode': widget.onMapTap != null,
      'recenter': recenter,
      'markers': [
        for (final m in widget.markers)
          {
            'id': m.id,
            'lat': m.lat,
            'lng': m.lng,
            'label': m.label,
            'selected': m.selected,
            'isPin': m.isPin,
          },
      ],
    });
  }

  void _initJsMap() {
    if (_created || !mounted) return;
    if (!Env.hasMapTilerConfig) {
      setState(() {
        _loading = false;
        _error = 'MAPTILER_API_KEY is not configured in env/maps.env.';
      });
      return;
    }

    _created = _jsMapCreate(
      _containerId,
      _encodeConfig(
        lat: widget.centerLat,
        lng: widget.centerLng,
        zoom: widget.zoom,
      ),
      ((JSString id) {
        if (mounted) widget.onMarkerTap?.call(id.toDart);
      }).toJS,
      ((JSString status) {
        if (!mounted) return;
        final s = status.toDart;
        if (s == 'ready') {
          setState(() {
            _loading = false;
            _error = null;
          });
        } else if (s.startsWith('error:')) {
          setState(() {
            _loading = false;
            _error = s.substring(6);
          });
        }
      }).toJS,
      widget.onMapTap == null
          ? null
          : ((JSNumber lat, JSNumber lng) {
              if (mounted) {
                widget.onMapTap?.call(lat.toDartDouble, lng.toDartDouble);
              }
            }).toJS,
    );
  }

  @override
  void didUpdateWidget(covariant _WebMapTilerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach();
      _attachController();
    }
    if (_created) {
      final centerChanged = oldWidget.centerLat != widget.centerLat ||
          oldWidget.centerLng != widget.centerLng;
      _jsMapUpdate(
        _containerId,
        _encodeConfig(
          lat: widget.centerLat,
          lng: widget.centerLng,
          zoom: widget.zoom,
          recenter: centerChanged,
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.controller?.detach();
    if (_created) {
      try {
        _jsMapDestroy(_containerId);
      } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        HtmlElementView(
          viewType: _viewType,
          onPlatformViewCreated: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _initJsMap());
          },
        ),
        if (_loading)
          IgnorePointer(
            child: Container(
              color: AppColors.ink.withValues(alpha: 0.72),
              alignment: Alignment.center,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.lime,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Loading MapTiler map…',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        if (_error != null)
          Container(
            color: AppColors.ink.withValues(alpha: 0.92),
            padding: const EdgeInsets.all(20),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.mapPinOff,
                  size: 24,
                  color: AppColors.bad,
                ),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: AppColors.fg),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
