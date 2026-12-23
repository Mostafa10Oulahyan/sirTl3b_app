import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/auth/clerk_auth_service.dart';
import '../../core/env/env.dart';
import '../../core/supabase/supabase_service.dart';
import '../db_types.dart';
import 'profile_repository.dart';

/// Repository for `public.user_devices` (Firebase Cloud Messaging token registrations).
///
/// Enforces:
///   - Multiple active devices per Clerk user.
///   - Unique active `fcm_token` ownership (refreshing or re-signing on the same device
///     atomically binds the token to the authenticated Clerk identity).
///   - Users can never read or deactivate another user's device tokens.
abstract class DeviceRepository {
  Future<DbUserDevice> registerDevice({
    required ClerkAuthUser caller,
    required String fcmToken,
    required String platform,
    String? deviceName,
  });

  Future<bool> unregisterDevice({
    required String callerClerkUserId,
    required String fcmToken,
  });

  Future<List<DbUserDevice>> listMyDevices({
    required String callerClerkUserId,
  });

  /// Deactivates an invalid/unregistered FCM token reported by the messaging SDK or server.
  Future<void> deactivateInvalidToken({
    required String callerClerkUserId,
    required String fcmToken,
  });
}

class SupabaseDeviceRepository implements DeviceRepository {
  SupabaseDeviceRepository({required this.client});

  final SupabaseClient client;

  @override
  Future<DbUserDevice> registerDevice({
    required ClerkAuthUser caller,
    required String fcmToken,
    required String platform,
    String? deviceName,
  }) async {
    if (!caller.canAccessApp) {
      throw const RepositorySecurityException(
        'EMAIL_VERIFICATION_REQUIRED',
        'Verify your email address before registering push notifications.',
      );
    }

    final res = await client.rpc(
      'register_user_device',
      params: {
        'p_fcm_token': fcmToken.trim(),
        'p_platform': platform.trim().toLowerCase(),
        'p_device_name': deviceName?.trim(),
      },
    );
    final map = res is List && res.isNotEmpty
        ? Map<String, dynamic>.from(res.first as Map)
        : Map<String, dynamic>.from(res as Map);
    return DbUserDevice.fromJson(map);
  }

  @override
  Future<bool> unregisterDevice({
    required String callerClerkUserId,
    required String fcmToken,
  }) async {
    final res = await client.rpc(
      'unregister_user_device',
      params: {'p_fcm_token': fcmToken.trim()},
    );
    return res == true;
  }

  @override
  Future<List<DbUserDevice>> listMyDevices({
    required String callerClerkUserId,
  }) async {
    final rows = await client
        .from('user_devices')
        .select(
          'id, profile_id, clerk_user_id, platform, device_name, is_active, last_seen_at, created_at, updated_at',
        )
        .order('last_seen_at', ascending: false);
    return (rows as List)
        .map((r) => DbUserDevice.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<void> deactivateInvalidToken({
    required String callerClerkUserId,
    required String fcmToken,
  }) async {
    await unregisterDevice(
      callerClerkUserId: callerClerkUserId,
      fcmToken: fcmToken,
    );
  }
}

class InMemoryDeviceRepository implements DeviceRepository {
  InMemoryDeviceRepository({this.profileRepository});

  final ProfileRepository? profileRepository;
  int _idSeq = 1;
  final Map<String, DbUserDevice> _byToken = {};

  static const Set<String> _validPlatforms = {'android', 'ios', 'web'};

  @override
  Future<DbUserDevice> registerDevice({
    required ClerkAuthUser caller,
    required String fcmToken,
    required String platform,
    String? deviceName,
  }) async {
    if (!caller.canAccessApp) {
      throw const RepositorySecurityException(
        'EMAIL_VERIFICATION_REQUIRED',
        'Verify your email address before registering FCM devices.',
      );
    }

    final cleanToken = fcmToken.trim();
    final cleanPlatform = platform.trim().toLowerCase();
    if (cleanToken.length < 16) {
      throw const RepositorySecurityException(
        'INVALID_ARGUMENT',
        'fcm_token must be at least 16 characters.',
      );
    }
    if (!_validPlatforms.contains(cleanPlatform)) {
      throw const RepositorySecurityException(
        'INVALID_ARGUMENT',
        'platform must be android, ios, or web.',
      );
    }

    final profile = await profileRepository?.getMyProfile(
      callerClerkUserId: caller.clerkUserId,
    );
    final profileId = profile?.id ?? 'prof_${caller.clerkUserId}';
    final now = DateTime.now().toUtc();

    final existing = _byToken[cleanToken];
    final saved = existing == null
        ? DbUserDevice(
            id: 'dev_${_idSeq++}',
            profileId: profileId,
            clerkUserId: caller.clerkUserId,
            fcmToken: cleanToken,
            platform: cleanPlatform,
            deviceName: deviceName?.trim(),
            isActive: true,
            lastSeenAt: now,
            createdAt: now,
            updatedAt: now,
          )
        : existing.copyWith(
            profileId: profileId,
            clerkUserId: caller.clerkUserId,
            fcmToken: cleanToken,
            platform: cleanPlatform,
            deviceName: deviceName?.trim() ?? existing.deviceName,
            isActive: true,
            lastSeenAt: now,
            updatedAt: now,
          );

    _byToken[cleanToken] = saved;
    return saved;
  }

  @override
  Future<bool> unregisterDevice({
    required String callerClerkUserId,
    required String fcmToken,
  }) async {
    final cleanToken = fcmToken.trim();
    final existing = _byToken[cleanToken];
    if (existing == null ||
        existing.clerkUserId != callerClerkUserId ||
        !existing.isActive) {
      return false;
    }
    _byToken[cleanToken] = existing.copyWith(
      isActive: false,
      updatedAt: DateTime.now().toUtc(),
    );
    return true;
  }

  @override
  Future<List<DbUserDevice>> listMyDevices({
    required String callerClerkUserId,
  }) async {
    // Mirrors PostgreSQL RLS + column-level grants: returns ONLY the caller's devices,
    // and hides raw `fcmToken` in read projections so tokens are never leaked.
    return _byToken.values
        .where((d) => d.clerkUserId == callerClerkUserId)
        .map((d) => d.copyWith(clearFcmToken: true))
        .toList();
  }

  @override
  Future<void> deactivateInvalidToken({
    required String callerClerkUserId,
    required String fcmToken,
  }) async {
    await unregisterDevice(
      callerClerkUserId: callerClerkUserId,
      fcmToken: fcmToken,
    );
  }
}

DeviceRepository createDefaultDeviceRepository({
  ProfileRepository? profileRepository,
}) {
  if (SupabaseService.isInitialized &&
      Env.appEnv != 'test' &&
      (Env.hasClerkConfig || !Env.useMockData)) {
    return SupabaseDeviceRepository(client: SupabaseService.client);
  }
  return InMemoryDeviceRepository(profileRepository: profileRepository);
}
