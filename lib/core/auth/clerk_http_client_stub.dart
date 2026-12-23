import 'package:http/http.dart' as http;

/// Native (iOS / Android / Desktop / VM test) HTTP client factory.
http.Client createClerkHttpClient() => http.Client();
