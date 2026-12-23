import 'dart:async';
import 'dart:convert';

import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'clerk_http_client_stub.dart'
    if (dart.library.js_interop) 'clerk_http_client_web.dart';

/// Platform-aware [clerk.HttpService] that bridges `package:clerk_auth` across
/// both Native (Android / iOS / Desktop) and Web browsers (`localhost` & HTTPS).
///
/// Why this is required on Flutter Web:
///   1. Browsers automatically attach an `Origin` header on cross-origin
///      requests to `https://<instance>.clerk.accounts.dev/v1/...`.
///   2. Clerk's Frontend API strictly rejects any request that carries BOTH
///      `Origin` and `Authorization` headers (`origin_authorization_headers_conflict`).
///   3. `package:clerk_auth` (`0.0.18-beta`) is native-first: it appends
///      `_is_native=true`, `_clerk_js_version=4.70.0` (Core 2), and an
///      `Authorization` header once `/v1/client` returns a token.
///
/// On Web (`kIsWeb`), this service:
///   - Uses `BrowserClient(withCredentials: true)` so Clerk's browser cookies
///     (`__client`, `__session`) are stored and sent automatically.
///   - Strips the `Authorization` header on outbound browser requests so it
///     never conflicts with the browser's `Origin` header.
///   - Removes `_is_native`, upgrades `_clerk_js_version` to Core 3 (`6.50.6`),
///     and attaches Clerk's `__clerk_db_jwt` development-browser token for
///     `*.accounts.dev` cross-origin local development.
///   - Mirrors the active web token into the local `http.Response` headers map
///     returned to `clerk_auth`'s `TokenCache` so session token minting
///     (`/v1/client/sessions/<id>/tokens`) continues to work seamlessly for
///     Supabase Third-Party Auth.
///
/// On Native (`!kIsWeb`), requests pass through unchanged with standard
/// `Authorization` bearer headers.
class ClerkPlatformHttpService implements clerk.HttpService {
  ClerkPlatformHttpService({
    this.persistor,
    bool? isWebOverride,
    this.clientOverride,
  }) : _isWeb = isWebOverride ?? kIsWeb;

  static const String clerkCore3JsVersion = '6.50.6';
  static const String _kPersistedDbJwtKey = '_sirtl3b_clerk_web_db_jwt';

  final clerk.Persistor? persistor;
  final bool _isWeb;
  final http.Client? clientOverride;

  clerk.Persistor? get _persistor => persistor;
  http.Client? get _clientOverride => clientOverride;

  http.Client? _client;
  String? _devBrowserToken;
  Future<String?>? _bootstrapFuture;

  http.Client get _activeClient =>
      _client ??= (_clientOverride ?? createClerkHttpClient());

  @override
  Future<void> initialize() async {
    _client ??= (_clientOverride ?? createClerkHttpClient());
    if (!_isWeb) return;

    // 1. Check if Clerk redirected back to our web app with `?__clerk_db_jwt=...`
    final urlDbJwt = Uri.base.queryParameters['__clerk_db_jwt'];
    if (urlDbJwt != null && urlDbJwt.trim().isNotEmpty) {
      await _saveDevBrowserToken(urlDbJwt.trim());
      return;
    }

    // 2. Restore previously persisted dev-browser JWT across page reloads.
    final cached = await _persistor?.read<String>(_kPersistedDbJwtKey);
    if (cached != null && cached.trim().isNotEmpty) {
      _devBrowserToken = cached.trim();
    }
  }

  @override
  void terminate() {
    if (_clientOverride == null) {
      _client?.close();
    }
    _client = null;
  }

  Future<void> _saveDevBrowserToken(String token) async {
    _devBrowserToken = token;
    await _persistor?.write(_kPersistedDbJwtKey, token);
  }

  Future<void> clearWebTokens() async {
    _devBrowserToken = null;
    _bootstrapFuture = null;
    await _persistor?.delete(_kPersistedDbJwtKey);
  }

  bool _needsDevBrowserJwt(Uri uri) =>
      uri.host.endsWith('.accounts.dev') || uri.host.contains('.clerk.');

  Future<String?> _ensureDevBrowserToken(Uri targetUri) async {
    if (!_isWeb || !_needsDevBrowserJwt(targetUri)) return null;
    if (_devBrowserToken != null && _devBrowserToken!.isNotEmpty) {
      return _devBrowserToken;
    }
    if (_bootstrapFuture != null) return _bootstrapFuture;

    final completer = Completer<String?>();
    _bootstrapFuture = completer.future;

    try {
      final devUri = Uri(
        scheme: targetUri.scheme,
        host: targetUri.host,
        port: targetUri.hasPort ? targetUri.port : null,
        path: '/v1/dev_browser',
      );
      final resp = await _activeClient.post(devUri);
      if (resp.statusCode >= 200 && resp.statusCode < 300 && resp.body.isNotEmpty) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          final tok = decoded['token']?.toString().trim();
          if (tok != null && tok.isNotEmpty) {
            await _saveDevBrowserToken(tok);
            completer.complete(tok);
            return tok;
          }
        }
      }
      completer.complete(null);
      return null;
    } catch (_) {
      completer.complete(null);
      return null;
    } finally {
      _bootstrapFuture = null;
    }
  }

  /// Transforms outbound query parameters for Clerk's browser Frontend API.
  Uri rewriteUriForPlatform(Uri uri, {String? devBrowserToken}) {
    if (!_isWeb) return uri;

    final qp = Map<String, String>.from(uri.queryParameters);
    qp.remove('_is_native');
    qp['_clerk_js_version'] = clerkCore3JsVersion;
    qp.putIfAbsent('__clerk_api_version', () => '2025-11-10');
    if (devBrowserToken != null && devBrowserToken.isNotEmpty) {
      qp['__clerk_db_jwt'] = devBrowserToken;
    }
    return uri.replace(queryParameters: qp);
  }

  /// Strips headers forbidden in browser CORS / `Origin` mode.
  Map<String, String> sanitizeHeadersForPlatform(Map<String, String>? headers) {
    if (headers == null) return <String, String>{};
    if (!_isWeb) return Map<String, String>.from(headers);

    final sanitized = <String, String>{};
    for (final entry in headers.entries) {
      final lower = entry.key.toLowerCase();
      if (lower == 'authorization' ||
          lower == 'clerk-api-version' ||
          lower == 'x-flutter-sdk-version' ||
          lower == 'x-mobile' ||
          lower == 'clerk-client-id') {
        continue;
      }
      sanitized[entry.key] = entry.value;
    }
    return sanitized;
  }

  @override
  Future<bool> ping(Uri uri, {required Duration timeout}) async {
    if (_isWeb) {
      // Avoid CORS preflight / HEAD failures on web; let actual FAPI call report errors.
      return true;
    }
    try {
      final result = await _activeClient.head(uri).timeout(timeout);
      return result.statusCode == 200;
    } on Exception {
      return false;
    }
  }

  @override
  Future<http.Response> send(
    clerk.HttpMethod method,
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic>? params,
    String? body,
  }) async {
    Uri effectiveUri = uri;
    clerk.HttpMethod effectiveMethod = method;
    if (_isWeb) {
      final devTok = await _ensureDevBrowserToken(uri);
      effectiveUri = rewriteUriForPlatform(uri, devBrowserToken: devTok);
      // On Web, `PUT /v1/client` resets and wipes any active browser / OAuth
      // callback session, whereas `GET /v1/client` fetches or creates the client
      // while preserving active sessions and OAuth state.
      if (method == clerk.HttpMethod.put && uri.path.endsWith('/client')) {
        effectiveMethod = clerk.HttpMethod.get;
      }
    }

    final request = http.Request(effectiveMethod.toString(), effectiveUri);
    request.headers.addAll(sanitizeHeadersForPlatform(headers));

    if (params != null) {
      request.bodyFields = {
        for (final e in params.entries)
          if (e.value != null) e.key: e.value.toString(),
      };
    }

    if (body != null) {
      request.body = body;
    }

    final streamed = await _activeClient.send(request);
    final resp = await http.Response.fromStream(streamed);

    if (!_isWeb) return resp;

    // On sign-out (`DELETE /v1/client`), clear cached web dev-browser token.
    if (method == clerk.HttpMethod.delete && uri.path.endsWith('/client')) {
      await clearWebTokens();
      return resp;
    }

    // Capture rotated dev-browser JWT if Clerk issued a fresh JWT in `clerk-db-jwt`.
    final headerDbJwt = resp.headers['clerk-db-jwt']?.trim();
    if (headerDbJwt != null && headerDbJwt.startsWith('eyJ')) {
      await _saveDevBrowserToken(headerDbJwt);
    }

    // Ensure `clerk_auth`'s internal `TokenCache` marks `hasClientToken = true`
    // so `/v1/client/sessions/<id>/tokens` works for Supabase Third-Party Auth.
    if (!resp.headers.containsKey('authorization')) {
      final patchedHeaders = Map<String, String>.from(resp.headers);
      patchedHeaders['authorization'] =
          (_devBrowserToken != null && _devBrowserToken!.isNotEmpty)
              ? _devBrowserToken!
              : 'clerk_web_cookie_session';
      return http.Response.bytes(
        resp.bodyBytes,
        resp.statusCode,
        headers: patchedHeaders,
        request: resp.request,
        isRedirect: resp.isRedirect,
        persistentConnection: resp.persistentConnection,
        reasonPhrase: resp.reasonPhrase,
      );
    }

    return resp;
  }

  @override
  Future<http.Response> sendByteStream(
    clerk.HttpMethod method,
    Uri uri,
    http.ByteStream byteStream,
    int length,
    Map<String, String> headers,
  ) async {
    Uri effectiveUri = uri;
    if (_isWeb) {
      final devTok = await _ensureDevBrowserToken(uri);
      effectiveUri = rewriteUriForPlatform(uri, devBrowserToken: devTok);
    }

    final request = http.MultipartRequest(method.toString(), effectiveUri);
    request.headers.addAll(sanitizeHeadersForPlatform(headers));
    request.files.add(
      http.MultipartFile(
        'file',
        byteStream,
        length,
        filename: byteStream.hashCode.toString(),
      ),
    );

    final streamed = await _activeClient.send(request);
    return http.Response.fromStream(streamed);
  }
}
