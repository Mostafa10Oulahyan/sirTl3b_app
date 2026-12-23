import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/clerk_auth_service.dart';
import '../env/env.dart';

/// Initializes and exposes the Supabase client configured with Clerk Third-Party Auth.
///
/// IMPORTANT:
/// - Supabase does NOT create a second authentication identity (`supabase.auth` is disabled
///   automatically by passing `accessToken` to [Supabase.initialize]).
/// - Every PostgREST, Storage, Realtime, and Edge Function call attaches the active Clerk
///   session JWT (`Authorization: Bearer <clerk_jwt>`), which PostgreSQL RLS validates via
///   `auth.jwt() ->> 'sub'` -> `private.current_profile_id()`.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;
  static SupabaseClient? _client;

  static bool get isInitialized => _initialized && _client != null;
  static SupabaseClient? get clientOrNull => _client;

  static SupabaseClient get client {
    final c = _client;
    if (c == null) {
      throw StateError(
        'SupabaseService is not initialized. Configure SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in env/supabase.env.',
      );
    }
    return c;
  }

  static Future<void> initialize({
    required ClerkAuthService clerkAuth,
  }) async {
    if (_initialized) return;
    if (!Env.hasSupabaseConfig || Env.appEnv == 'test') {
      return;
    }

    try {
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabasePublishableKey,
        accessToken: () async => await clerkAuth.getSessionToken(),
      );
      _client = Supabase.instance.client;
      _initialized = true;
    } catch (_) {
      // Safe fallback when running offline or before real credentials are configured.
      _initialized = false;
      _client = null;
    }
  }
}
