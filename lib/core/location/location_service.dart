import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../env/env.dart';
import 'location_service_stub.dart'
    if (dart.library.js_interop) 'location_service_web.dart';

@immutable
class DetectedLocation {
  const DetectedLocation({
    required this.lat,
    required this.lng,
    this.city,
    this.region,
    this.error,
  });

  final double lat;
  final double lng;
  final String? city;
  final String? region;
  final String? error;

  bool get hasCity => city != null && city!.trim().isNotEmpty;
}

/// Detects the user's real device GPS coordinates and resolves their local city
/// via MapTiler Cloud Reverse Geocoding API (no Google Maps APIs).
class LocationService {
  LocationService._();

  static Future<DetectedLocation?> detectCurrentLocation() async {
    final pos = await getPlatformCurrentPosition();
    if (pos == null || !pos.ok || pos.lat == null || pos.lng == null) {
      return DetectedLocation(
        lat: Env.defaultMapLat,
        lng: Env.defaultMapLng,
        error: pos?.error ?? 'Unable to detect your current location.',
      );
    }

    final geo = await reverseGeocodeCity(lat: pos.lat!, lng: pos.lng!);
    return DetectedLocation(
      lat: pos.lat!,
      lng: pos.lng!,
      city: geo.city,
      region: geo.region,
    );
  }

  /// Resolves `(lat, lng)` to a city & region name using MapTiler Geocoding API.
  static Future<({String? city, String? region})> reverseGeocodeCity({
    required double lat,
    required double lng,
  }) async {
    if (!Env.hasMapTilerConfig) {
      return (city: null, region: null);
    }
    try {
      final uri = Uri.parse(
        'https://api.maptiler.com/geocoding/${lng.toStringAsFixed(6)},${lat.toStringAsFixed(6)}.json'
        '?key=${Uri.encodeQueryComponent(Env.maptilerApiKey)}'
        '&types=municipality,place,subregion'
        '&language=en',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return (city: null, region: null);
      }
      final body = jsonDecode(resp.body);
      if (body is! Map<String, dynamic>) return (city: null, region: null);
      final features = body['features'];
      if (features is! List || features.isEmpty) {
        return (city: null, region: null);
      }

      String? municipality;
      String? place;
      String? region;
      for (final raw in features) {
        if (raw is! Map) continue;
        final types = (raw['place_type'] as List?)
                ?.map((e) => e.toString().toLowerCase())
                .toList() ??
            const <String>[];
        final rawText = (raw['text_en'] ?? raw['text'] ?? '').toString().trim();
        final text = _cleanLocalizedLabel(rawText);
        if (text.isEmpty) continue;
        if (municipality == null && types.contains('municipality')) {
          municipality = _normalizeMoroccoCity(text);
        } else if (place == null && types.contains('place')) {
          place = _normalizeMoroccoCity(text);
        } else if (region == null && types.contains('subregion')) {
          region = text;
        }
      }

      String? city = municipality ?? place;
      if (city == null && features.first is Map) {
        final fallback = _cleanLocalizedLabel(
          (features.first['text_en'] ?? features.first['text'] ?? '')
              .toString()
              .trim(),
        );
        if (fallback.isNotEmpty) city = _normalizeMoroccoCity(fallback);
      }

      return (city: city, region: region);
    } catch (_) {
      return (city: null, region: null);
    }
  }

  /// Strips duplicate Tifinagh/Arabic scripts concatenated onto Latin place labels
  /// (e.g. `"Agadir ⴰⴳⴰⴷⵉⵔ أكادير"` -> `"Agadir"`).
  static String _cleanLocalizedLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final latinPart =
        RegExp(r"^[A-Za-zÀ-ÿ0-9\s\-']+").firstMatch(trimmed)?.group(0)?.trim();
    if (latinPart != null && latinPart.length >= 2) {
      return latinPart;
    }
    return trimmed;
  }

  static String _normalizeMoroccoCity(String raw) {
    final low = raw.trim().toLowerCase();
    if (low.contains('tanger') || low.contains('tangier')) return 'Tangier';
    if (low.contains('tetouan') || low.contains('tétouan')) return 'Tetouan';
    if (low.contains('fès') || low == 'fes' || low == 'fez') return 'Fes';
    if (low.contains('meknès') || low.contains('meknes')) return 'Meknes';
    if (low.contains('kénitra') || low.contains('kenitra')) return 'Kenitra';
    if (low.contains('marrakesh') || low.contains('marrakech')) {
      return 'Marrakech';
    }
    if (low.contains('casablanca')) return 'Casablanca';
    if (low.contains('rabat')) return 'Rabat';
    if (low.contains('agadir')) return 'Agadir';
    if (low.contains('oujda')) return 'Oujda';
    return raw.trim();
  }
}
