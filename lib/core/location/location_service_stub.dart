Future<({bool ok, double? lat, double? lng, String? error})?>
    getPlatformCurrentPosition() async {
  return (
    ok: false,
    lat: null,
    lng: null,
    error: 'GPS auto-detection is enabled in Web browsers; select your city manually here.',
  );
}
