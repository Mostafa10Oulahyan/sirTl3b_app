import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// Web HTTP client factory with `withCredentials = true` so Clerk Frontend API
/// browser cookies (`__client`, `__session`) are sent and stored cross-origin.
http.Client createClerkHttpClient() => BrowserClient()..withCredentials = true;
