import 'dart:convert';
import 'dart:js_interop';

@JS('sirtl3bLocation.getCurrentPosition')
external JSPromise<JSString> _jsGetCurrentPosition();

Future<({bool ok, double? lat, double? lng, String? error})?>
    getPlatformCurrentPosition() async {
  try {
    final raw = (await _jsGetCurrentPosition().toDart).toDart;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return (
      ok: map['ok'] == true,
      lat: (map['lat'] as num?)?.toDouble(),
      lng: (map['lng'] as num?)?.toDouble(),
      error: map['error']?.toString(),
    );
  } catch (e) {
    return (
      ok: false,
      lat: null,
      lng: null,
      error: 'Could not read browser location: $e',
    );
  }
}
