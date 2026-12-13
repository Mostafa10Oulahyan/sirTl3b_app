import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/auth/clerk_auth_service.dart';
import '../../core/env/env.dart';
import '../../core/supabase/supabase_service.dart';
import '../db_types.dart';

class RepositorySecurityException implements Exception {
  const RepositorySecurityException(this.code, this.message);
  final String code;
  final String message;

  @override
  String toString() => 'RepositorySecurityException($code: $message)';
}

/// Repository managing Clerk-backed user profiles and multi-tenant membership visibility.
abstract class ProfileRepository {
  /// Synchronizes an authenticated Clerk identity into Supabase (`clerk-sync-profile` / `sync_clerk_user`).
  /// Note: In production, the Edge Function verifies the Clerk JWT against Clerk JWKS and fetches
  /// verification status directly from Clerk Backend API rather than trusting client flags.
  Future<DbProfile> syncAuthenticatedClerkUser(
    ClerkAuthUser clerkUser, {
    String? locale,
  });

  /// Fetches the caller's own profile (`get_my_auth_profile`).
  Future<DbProfile?> getMyProfile({required String callerClerkUserId});

  /// Updates ONLY safe user-editable columns (`display_name`, `username`, `locale`, `avatar_url`).
  /// Attempting to pass privileged/verification fields in [rawPatch] throws `FORBIDDEN_COLUMN_UPDATE`.
  Future<DbProfile> updateMyProfile({
    required String callerClerkUserId,
    String? displayName,
    String? username,
    String? locale,
    String? avatarUrl,
    Map<String, Object?>? rawPatch,
  });

  /// Lists tenants visible to [callerClerkUserId] (strictly isolated by active tenant membership).
  Future<List<DbTenant>> listMyTenants({required String callerClerkUserId});
}

/// Production Supabase implementation backed by Edge Function `clerk-sync-profile` and PostgreSQL RLS.
class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository({
    required this.client,
    required this.clerkAuth,
  });

  final SupabaseClient client;
  final ClerkAuthService clerkAuth;

  static const Set<String> _allowedClientColumns = {
    'display_name',
    'username',
    'locale',
    'avatar_url',
  };

  @override
  Future<DbProfile> syncAuthenticatedClerkUser(
    ClerkAuthUser clerkUser, {
    String? locale,
  }) async {
    final token = await clerkAuth.getSessionToken();
    if (token == null || token.isEmpty) {
      throw const RepositorySecurityException(
        'NOT_AUTHENTICATED',
        'Missing active Clerk session token.',
      );
    }

    final resp = await client.functions.invoke(
      Env.clerkSyncFunction,
      headers: {'Authorization': 'Bearer $token'},
      body: {if (locale != null) 'locale': locale},
    );

    final data = resp.data;
    if (resp.status >= 400 || data is! Map) {
      final err = data is Map ? (data['error']?.toString() ?? 'SYNC_FAILED') : 'SYNC_FAILED';
      throw RepositorySecurityException('SYNC_FAILED', err);
    }

    final profileJson = Map<String, dynamic>.from(
      (data['profile'] as Map?) ?? const <String, dynamic>{},
    );
    return DbProfile.fromJson(profileJson);
  }

  @override
  Future<DbProfile?> getMyProfile({required String callerClerkUserId}) async {
    final rows = await client.rpc('get_my_auth_profile');
    if (rows is List && rows.isNotEmpty) {
      return DbProfile.fromJson(Map<String, dynamic>.from(rows.first as Map));
    }
    if (rows is Map) {
      return DbProfile.fromJson(Map<String, dynamic>.from(rows));
    }
    return null;
  }

  @override
  Future<DbProfile> updateMyProfile({
    required String callerClerkUserId,
    String? displayName,
    String? username,
    String? locale,
    String? avatarUrl,
    Map<String, Object?>? rawPatch,
  }) async {
    if (rawPatch != null) {
      for (final key in rawPatch.keys) {
        if (!_allowedClientColumns.contains(key)) {
          throw RepositorySecurityException(
            'FORBIDDEN_COLUMN_UPDATE',
            'Client cannot modify protected profile column "$key".',
          );
        }
      }
    }

    final payload = <String, dynamic>{
      if (displayName != null) 'display_name': displayName.trim(),
      if (username != null) 'username': username.trim(),
      if (locale != null) 'locale': locale.trim(),
      if (avatarUrl != null) 'avatar_url': avatarUrl.trim(),
      ...?rawPatch,
    };

    final updated = await client
        .from('profiles')
        .update(payload)
        .eq('clerk_user_id', callerClerkUserId)
        .select()
        .single();
    return DbProfile.fromJson(updated);
  }

  @override
  Future<List<DbTenant>> listMyTenants({
    required String callerClerkUserId,
  }) async {
    final rows = await client.from('tenants').select();
    return (rows as List)
        .map((r) => DbTenant.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }
}

/// Deterministic in-memory mirror of Supabase PostgreSQL `profiles` + `tenants` + `tenant_members`
/// enforcing identical uniqueness, 2x2 verification policy, column privileges, and RLS tenant isolation.
class InMemoryProfileRepository implements ProfileRepository {
  int _uuidSeq = 1;
  final Map<String, DbProfile> _profilesByClerkId = {};
  final Map<String, DbTenant> _tenantsById = {};
  final List<DbTenantMember> _memberships = [];

  static const Set<String> _allowedClientColumns = {
    'display_name',
    'username',
    'locale',
    'avatar_url',
  };

  /// Seeds a tenant & membership for multi-tenant isolation tests and offline mode.
  void seedTenantWithMember({
    required DbTenant tenant,
    required String memberProfileId,
    required String role,
  }) {
    _tenantsById[tenant.id] = tenant;
    _memberships.removeWhere(
      (m) => m.tenantId == tenant.id && m.userId == memberProfileId,
    );
    _memberships.add(
      DbTenantMember(
        id: 'tm_${_memberships.length + 1}',
        tenantId: tenant.id,
        userId: memberProfileId,
        role: role,
        status: 'active',
      ),
    );
  }

  @override
  Future<DbProfile> syncAuthenticatedClerkUser(
    ClerkAuthUser clerkUser, {
    String? locale,
  }) async {
    final clerkId = clerkUser.clerkUserId.trim();
    if (clerkId.length < 3) {
      throw const RepositorySecurityException(
        'INVALID_ARGUMENT',
        'clerk_user_id is required.',
      );
    }

    String? normalizedPhone;
    if (clerkUser.phoneNumber != null &&
        clerkUser.phoneNumber!.trim().isNotEmpty) {
      normalizedPhone = ClerkPhoneValidator.normalizeE164(
        clerkUser.phoneNumber!,
      );
      if (normalizedPhone == null) {
        throw const RepositorySecurityException(
          'INVALID_PHONE',
          'phone_number must be valid international E.164.',
        );
      }
    }

    // Prevent duplicate verified phone ownership across distinct Clerk users.
    // Note: Unverified matching phone/email NEVER merges into another Clerk user's profile!
    if (normalizedPhone != null && clerkUser.phoneVerified) {
      final conflict = _profilesByClerkId.values.any(
        (p) =>
            p.phoneNumber == normalizedPhone &&
            p.phoneVerified &&
            p.clerkUserId != clerkId,
      );
      if (conflict) {
        throw const RepositorySecurityException(
          'PHONE_ALREADY_USED',
          'Verified phone number already belongs to another Clerk identity.',
        );
      }
    }

    if (clerkUser.username != null && clerkUser.username!.trim().isNotEmpty) {
      final lowerUser = clerkUser.username!.trim().toLowerCase();
      final usernameConflict = _profilesByClerkId.values.any(
        (p) =>
            p.username?.toLowerCase() == lowerUser && p.clerkUserId != clerkId,
      );
      if (usernameConflict) {
        throw const RepositorySecurityException(
          'USERNAME_TAKEN',
          'Username is already taken.',
        );
      }
    }

    final now = DateTime.now().toUtc();
    final existing = _profilesByClerkId[clerkId];
    final resolvedLocale =
        (locale != null && ['en', 'fr', 'ar'].contains(locale))
            ? locale
            : (existing?.locale ?? 'fr');

    final profile = existing == null
        ? DbProfile(
            id: '00000000-0000-4000-8000-${(_uuidSeq++).toString().padLeft(12, '0')}',
            clerkUserId: clerkId,
            displayName: clerkUser.displayName ??
                clerkUser.username ??
                clerkUser.email?.split('@').first ??
                'Player',
            username: clerkUser.username,
            email: clerkUser.email?.toLowerCase(),
            phoneNumber: normalizedPhone,
            avatarUrl: clerkUser.avatarUrl,
            emailVerifiedAt: clerkUser.emailVerified
                ? (clerkUser.emailVerifiedAt ?? now)
                : null,
            phoneVerifiedAt: clerkUser.phoneVerified
                ? (clerkUser.phoneVerifiedAt ?? now)
                : null,
            locale: resolvedLocale,
            isActive: true,
            createdAt: now,
            updatedAt: now,
          )
        : existing.copyWith(
            displayName: clerkUser.displayName ?? existing.displayName,
            username: clerkUser.username ?? existing.username,
            email: clerkUser.email?.toLowerCase(),
            clearEmail: clerkUser.email == null,
            phoneNumber: normalizedPhone,
            clearPhone: normalizedPhone == null,
            avatarUrl: clerkUser.avatarUrl ?? existing.avatarUrl,
            emailVerifiedAt: clerkUser.emailVerified
                ? (clerkUser.emailVerifiedAt ?? existing.emailVerifiedAt ?? now)
                : null,
            clearEmailVerifiedAt: !clerkUser.emailVerified,
            phoneVerifiedAt: clerkUser.phoneVerified
                ? (clerkUser.phoneVerifiedAt ?? existing.phoneVerifiedAt ?? now)
                : null,
            clearPhoneVerifiedAt: !clerkUser.phoneVerified,
            locale: resolvedLocale,
            updatedAt: now,
          );

    _profilesByClerkId[clerkId] = profile;
    return profile;
  }

  @override
  Future<DbProfile?> getMyProfile({required String callerClerkUserId}) async {
    return _profilesByClerkId[callerClerkUserId];
  }

  /// RLS check: callers can only read their own profile (never another user's private profile).
  Future<DbProfile?> getProfileByIdAsUser({
    required String callerClerkUserId,
    required String targetProfileId,
  }) async {
    final me = _profilesByClerkId[callerClerkUserId];
    if (me == null || me.id != targetProfileId) {
      return null;
    }
    return me;
  }

  @override
  Future<DbProfile> updateMyProfile({
    required String callerClerkUserId,
    String? displayName,
    String? username,
    String? locale,
    String? avatarUrl,
    Map<String, Object?>? rawPatch,
  }) async {
    final me = _profilesByClerkId[callerClerkUserId];
    if (me == null) {
      throw const RepositorySecurityException(
        'NOT_AUTHENTICATED',
        'Profile not found for authenticated Clerk user.',
      );
    }
    if (!me.accessAllowed) {
      throw const RepositorySecurityException(
        'CONTACT_VERIFICATION_REQUIRED',
        'Verify email or phone before updating profile.',
      );
    }

    if (rawPatch != null) {
      for (final key in rawPatch.keys) {
        if (!_allowedClientColumns.contains(key)) {
          throw RepositorySecurityException(
            'FORBIDDEN_COLUMN_UPDATE',
            'Client is forbidden from modifying "$key" (column-level privilege denied).',
          );
        }
      }
    }

    final nextUsername =
        (rawPatch?['username'] as String?) ?? username ?? me.username;
    if (nextUsername != null && nextUsername.trim().isNotEmpty) {
      final conflict = _profilesByClerkId.values.any(
        (p) =>
            p.clerkUserId != callerClerkUserId &&
            p.username?.toLowerCase() == nextUsername.trim().toLowerCase(),
      );
      if (conflict) {
        throw const RepositorySecurityException(
          'USERNAME_TAKEN',
          'Username already exists.',
        );
      }
    }

    final updated = me.copyWith(
      displayName:
          (rawPatch?['display_name'] as String?) ?? displayName ?? me.displayName,
      username: nextUsername,
      locale: (rawPatch?['locale'] as String?) ?? locale ?? me.locale,
      avatarUrl:
          (rawPatch?['avatar_url'] as String?) ?? avatarUrl ?? me.avatarUrl,
      updatedAt: DateTime.now().toUtc(),
    );
    _profilesByClerkId[callerClerkUserId] = updated;
    return updated;
  }

  @override
  Future<List<DbTenant>> listMyTenants({
    required String callerClerkUserId,
  }) async {
    final me = _profilesByClerkId[callerClerkUserId];
    if (me == null || !me.accessAllowed) {
      return const <DbTenant>[];
    }
    final allowedTenantIds = _memberships
        .where((m) => m.userId == me.id && m.status == 'active')
        .map((m) => m.tenantId)
        .toSet();
    return _tenantsById.values
        .where((t) => allowedTenantIds.contains(t.id))
        .toList();
  }
}

ProfileRepository createDefaultProfileRepository({
  required ClerkAuthService clerkAuth,
}) {
  if (SupabaseService.isInitialized && !Env.useMockData) {
    return SupabaseProfileRepository(
      client: SupabaseService.client,
      clerkAuth: clerkAuth,
    );
  }
  return InMemoryProfileRepository();
}
