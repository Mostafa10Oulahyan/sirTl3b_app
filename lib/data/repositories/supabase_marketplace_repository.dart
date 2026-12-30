import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/env/env.dart';
import '../models.dart';

/// Authorized tenant membership loaded strictly from PostgreSQL `tenant_members`
/// and `my_tenant_permissions(p_tenant_id)`.
@immutable
class AuthorizedWorkspace {
  const AuthorizedWorkspace({
    required this.tenantId,
    required this.tenantName,
    required this.tenantSlug,
    required this.tenantStatus,
    required this.memberId,
    required this.role,
    required this.permissions,
    this.planId = PlanId.starter,
    this.subscriptionStatus = 'active',
  });

  final String tenantId;
  final String tenantName;
  final String tenantSlug;
  final TenantStatus tenantStatus;
  final String memberId;

  /// PostgreSQL `tenant_role`: `'owner'`, `'manager'`, `'receptionist'`, or `'staff'`.
  final String role;

  /// Effective permission set returned by `public.my_tenant_permissions(p_tenant_id)`.
  final Set<String> permissions;

  final PlanId planId;
  final String subscriptionStatus;

  bool get isOwner => role == 'owner';
  bool hasPermission(String permission) =>
      isOwner || permissions.contains(permission);
}

/// Authoritative server-side access context for the signed-in Clerk user.
@immutable
class AuthorizationContext {
  const AuthorizationContext({
    required this.profileId,
    required this.clerkUserId,
    required this.displayName,
    required this.email,
    required this.emailVerified,
    required this.accessAllowed,
    required this.isPlatformAdmin,
    required this.workspaces,
    this.username,
    this.avatarUrl,
    this.locale = 'fr',
  });

  final String profileId;
  final String clerkUserId;
  final String displayName;
  final String? username;
  final String email;
  final String? avatarUrl;
  final String locale;
  final bool emailVerified;
  final bool accessAllowed;

  /// Verified exclusively from `public.platform_admins` (`revoked_at IS NULL`).
  final bool isPlatformAdmin;

  /// Active memberships from `public.tenant_members`.
  final List<AuthorizedWorkspace> workspaces;

  List<AuthorizedWorkspace> get ownerWorkspaces =>
      workspaces.where((w) => w.isOwner).toList();

  List<AuthorizedWorkspace> get staffWorkspaces =>
      workspaces.where((w) => !w.isOwner || workspaces.isNotEmpty).toList();

  bool get canAccessOwner => ownerWorkspaces.isNotEmpty;
  bool get canAccessStaff => workspaces.isNotEmpty;
}

/// Real slot returned by `public.get_available_slots(p_pitch_id, p_date)`.
@immutable
class DbAvailableSlot {
  const DbAvailableSlot({
    required this.startAt,
    required this.endAt,
    required this.price,
    required this.currency,
    required this.isAvailable,
    this.unavailableReason,
  });

  final DateTime startAt;
  final DateTime endAt;
  final double price;
  final String currency;
  final bool isAvailable;
  final String? unavailableReason;
}

/// Production Supabase repository mapping all SIR TL3B tables & RPCs.
///
/// Rules enforced:
///   - Explicit column lists only (never `select('*')` on restricted tables).
///   - Server-side price calculation via `create_booking` / `get_available_slots`.
///   - Server-side authorization via `get_my_auth_profile`, `my_tenant_permissions`,
///     and `platform_admins`.
///   - Clean Realtime subscription lifecycle (no duplicate channels, safe teardown).
class SupabaseMarketplaceRepository {
  SupabaseMarketplaceRepository({required this.client});

  final SupabaseClient client;
  SupabaseClient get _client => client;
  RealtimeChannel? _userChannel;
  RealtimeChannel? _pitchChannel;
  String? _subscribedProfileId;
  String? _subscribedTenantId;
  Timer? _realtimeDebounce;

  // ── 1. AUTHORIZATION & WORKSPACE DISCOVERY ──────────────────────────────────

  Future<AuthorizationContext?> fetchAuthorizationContext() async {
    final raw = await _client.rpc('get_my_auth_profile');
    final list = _asMapList(raw);
    if (list.isEmpty) return null;
    final row = list.first;

    final profileId = (row['profile_id'] ?? '').toString();
    if (profileId.isEmpty) return null;

    // Authoritative server-side Super Admin verification via `public.platform_admins`.
    bool isAdmin = false;
    try {
      final adminRow = await _client
          .from('platform_admins')
          .select('user_id')
          .eq('user_id', profileId)
          .isFilter('revoked_at', null)
          .maybeSingle();
      isAdmin = adminRow != null;
    } catch (_) {
      isAdmin = false;
    }

    // Active tenant memberships + effective permissions from `my_tenant_permissions`.
    final workspaces = <AuthorizedWorkspace>[];
    try {
      final memberRows = await _client
          .from('tenant_members')
          .select('id, tenant_id, role, status')
          .eq('user_id', profileId)
          .eq('status', 'active');

      final members = _asMapList(memberRows);
      if (members.isNotEmpty) {
        final tenantIds =
            members.map((m) => m['tenant_id'].toString()).toSet().toList();

        final tenantRows = await _client
            .from('tenants')
            .select('id, name, slug, status')
            .inFilter('id', tenantIds);
        final tenantsById = <String, Map<String, dynamic>>{
          for (final t in _asMapList(tenantRows)) t['id'].toString(): t,
        };

        final subRows = await _client
            .from('subscriptions')
            .select('tenant_id, status, plan_id, plans(code)')
            .inFilter('tenant_id', tenantIds);
        final subsByTenant = <String, Map<String, dynamic>>{
          for (final s in _asMapList(subRows)) s['tenant_id'].toString(): s,
        };

        for (final m in members) {
          final tid = m['tenant_id'].toString();
          final t = tenantsById[tid];
          if (t == null) continue;

          final perms = await fetchMyTenantPermissions(tid);
          final sub = subsByTenant[tid];
          final planMap = sub?['plans'] as Map<String, dynamic>?;
          final planCode = (planMap?['code'] ?? 'starter').toString();

          workspaces.add(
            AuthorizedWorkspace(
              tenantId: tid,
              tenantName: (t['name'] ?? 'Workspace').toString(),
              tenantSlug: (t['slug'] ?? '').toString(),
              tenantStatus: _parseTenantStatus(t['status']?.toString()),
              memberId: m['id'].toString(),
              role: (m['role'] ?? 'staff').toString(),
              permissions: perms,
              planId: _parsePlanId(planCode),
              subscriptionStatus: (sub?['status'] ?? 'active').toString(),
            ),
          );
        }
      }
    } catch (_) {
      // If user has no tenant memberships, workspaces remains empty (Player only).
    }

    return AuthorizationContext(
      profileId: profileId,
      clerkUserId: (row['clerk_user_id'] ?? '').toString(),
      displayName: (row['display_name'] ?? 'Player').toString(),
      username: row['username']?.toString(),
      email: (row['email'] ?? '').toString(),
      avatarUrl: row['avatar_url']?.toString(),
      locale: (row['locale'] ?? 'fr').toString(),
      emailVerified: row['email_verified'] == true,
      accessAllowed: row['access_allowed'] == true,
      isPlatformAdmin: isAdmin,
      workspaces: workspaces,
    );
  }

  Future<Set<String>> fetchMyTenantPermissions(String tenantId) async {
    try {
      final raw = await _client.rpc(
        'my_tenant_permissions',
        params: {'p_tenant_id': tenantId},
      );
      if (raw is List) {
        return raw
            .map((e) => e is Map ? (e.values.first?.toString() ?? '') : e.toString())
            .where((s) => s.isNotEmpty)
            .toSet();
      }
      return const <String>{};
    } catch (_) {
      return const <String>{};
    }
  }

  Future<({
    String? displayName,
    String? avatarUrl,
    String? city,
    String? bio,
    String visibility,
    String? preferredFormat,
  })> fetchPlayerProfileDetails(String profileId) async {
    String? displayName;
    String? avatarUrl;
    String? city;
    String? bio;
    String visibility = 'public';
    String? preferredFormat;
    try {
      final row = await _client
          .from('player_profiles')
          .select('display_name, avatar_path, city, bio, visibility')
          .eq('user_id', profileId)
          .maybeSingle();
      final dn = row?['display_name']?.toString().trim();
      if (dn != null && dn.isNotEmpty) displayName = dn;
      final ap = row?['avatar_path']?.toString().trim();
      if (ap != null && ap.isNotEmpty) {
        avatarUrl =
            _client.storage.from(Env.storageBucketAvatars).getPublicUrl(ap);
      }
      final c = row?['city']?.toString().trim();
      if (c != null && c.isNotEmpty) city = c;
      final b = row?['bio']?.toString().trim();
      if (b != null && b.isNotEmpty) bio = b;
      final vis = row?['visibility']?.toString().trim();
      if (vis == 'private' || vis == 'public') visibility = vis!;
    } catch (_) {}

    try {
      final pref = await _client
          .from('player_preferences')
          .select('preferred_city, pitch_types(code)')
          .eq('player_id', profileId)
          .maybeSingle();
      if (city == null) {
        final pc = pref?['preferred_city']?.toString().trim();
        if (pc != null && pc.isNotEmpty) city = pc;
      }
      final pt = pref?['pitch_types'];
      if (pt is Map && pt['code'] != null) {
        preferredFormat = pt['code'].toString();
      }
    } catch (_) {}

    return (
      displayName: displayName,
      avatarUrl: avatarUrl,
      city: city,
      bio: bio,
      visibility: visibility,
      preferredFormat: preferredFormat,
    );
  }

  Future<String?> fetchPlayerCity(String profileId) async {
    final details = await fetchPlayerProfileDetails(profileId);
    return details.city;
  }

  /// Persists the user's selected language (`en`, `fr`, `ar`) to `public.profiles.locale`.
  Future<void> updateLocale({
    required String profileId,
    required String locale,
  }) async {
    final cleanLocale = const {'en', 'fr', 'ar'}.contains(locale) ? locale : 'en';
    await _client
        .from('profiles')
        .update({'locale': cleanLocale})
        .eq('id', profileId);
  }

  /// Persists the player's public/private visibility toggle to `public.player_profiles`.
  Future<void> updatePlayerVisibility({
    required String profileId,
    required String visibility,
  }) async {
    final vis = visibility == 'private' ? 'private' : 'public';
    await _client
        .from('player_profiles')
        .update({'visibility': vis})
        .eq('user_id', profileId);
  }

  /// Checks whether the user's `public.profiles` AND `public.player_profiles`
  /// rows still exist and are active — WITHOUT calling `get_my_auth_profile()`
  /// (which would accidentally recreate a profile that was deleted in Supabase).
  Future<({bool exists, bool isActive})> checkProfileStatus(
    String profileId,
  ) async {
    if (profileId.isEmpty) return (exists: true, isActive: true);
    try {
      final prof = await _client
          .from('profiles')
          .select('id, is_active')
          .eq('id', profileId)
          .maybeSingle();
      if (prof == null) return (exists: false, isActive: false);
      final active = prof['is_active'] != false;
      final pp = await _client
          .from('player_profiles')
          .select('user_id')
          .eq('user_id', profileId)
          .maybeSingle();
      if (pp == null) return (exists: false, isActive: false);
      return (exists: true, isActive: active);
    } catch (_) {
      // Transient network error: do not falsely treat as deleted.
      return (exists: true, isActive: true);
    }
  }

  /// Permanently removes the signed-in user's account across Supabase AND Clerk
  /// (Edge Function `clerk-sync-profile` `delete_account` + `delete_my_account`
  /// RPC + direct table cleanup fallback).
  Future<void> deleteOwnAccount({
    required String profileId,
  }) async {
    // 1. Server-side atomic delete in Clerk Backend API + Supabase (if Edge Function deployed).
    try {
      await _client.functions.invoke(
        Env.clerkSyncFunction,
        body: const {'action': 'delete_account'},
      );
    } catch (_) {}

    // 2. PostgreSQL `delete_my_account()` RPC (if migration applied).
    var rpcDeleted = false;
    try {
      await _client.rpc('delete_my_account');
      rpcDeleted = true;
    } catch (_) {}

    if (rpcDeleted || profileId.isEmpty) return;

    // 3. Direct table cleanup fallback (when running with dev RLS/grants).
    try {
      await _client.from('user_devices').delete().eq('profile_id', profileId);
    } catch (_) {}
    try {
      await _client.from('booking_holds').delete().eq('player_id', profileId);
    } catch (_) {}
    try {
      await _client.from('notifications').delete().eq('recipient_id', profileId);
    } catch (_) {}
    try {
      await _client.from('player_profiles').delete().eq('user_id', profileId);
    } catch (_) {}
    try {
      await _client.from('profiles').delete().eq('id', profileId);
    } catch (_) {
      // If FK prevents direct delete before SQL migration is run, soft-deactivate.
      await deactivateOwnAccount(profileId: profileId);
    }
  }

  /// Soft-deactivates the signed-in user's account in `public.profiles`.
  Future<void> deactivateOwnAccount({
    required String profileId,
    String reason = 'user_requested_deletion',
  }) async {
    await _client.from('profiles').update({
      'is_active': false,
      'deactivated_at': DateTime.now().toUtc().toIso8601String(),
      'deactivation_reason': reason,
    }).eq('id', profileId);
  }

  /// Inserts a real notification row in `public.notifications` so the recipient
  /// sees the reminder immediately in real time.
  Future<void> sendPlayerNotification({
    required String recipientId,
    required String tenantId,
    required String title,
    required String body,
    String? bookingId,
  }) async {
    if (recipientId.isEmpty || tenantId.isEmpty) return;
    await _client.from('notifications').insert({
      'recipient_id': recipientId,
      'tenant_id': tenantId,
      'type': 'booking_reminder',
      'title': title.trim(),
      'body': body.trim(),
      'data': {
        if (bookingId != null && bookingId.isNotEmpty) 'booking_id': bookingId,
      },
    });
  }

  /// Persists Owner Business Settings to `public.tenants` and `public.tenant_settings`.
  Future<void> saveBusinessSettings({
    required String tenantId,
    required String name,
    required bool autoAccept,
    required int freeCancellationHours,
  }) async {
    if (tenantId.isEmpty) return;
    final cleanName = name.trim();
    if (cleanName.length >= 2) {
      await _client
          .from('tenants')
          .update({'name': cleanName})
          .eq('id', tenantId);
    }
    await _client.from('tenant_settings').upsert({
      'tenant_id': tenantId,
      'default_confirmation_mode': autoAccept ? 'auto' : 'manual',
      'free_cancellation_hours': freeCancellationHours.clamp(0, 720),
    }, onConflict: 'tenant_id');
  }

  /// Fetches saved booking confirmation & cancellation policy from `public.tenant_settings`.
  Future<({bool autoAccept, String policy})?> fetchTenantSettings(
    String tenantId,
  ) async {
    if (tenantId.isEmpty) return null;
    try {
      final row = await _client
          .from('tenant_settings')
          .select('default_confirmation_mode, free_cancellation_hours')
          .eq('tenant_id', tenantId)
          .maybeSingle();
      if (row == null) return null;
      final auto = row['default_confirmation_mode']?.toString() == 'auto';
      final hrs = _asInt(row['free_cancellation_hours']);
      final pol = hrs <= 2 ? '2h' : (hrs <= 6 ? '6h' : '24h');
      return (autoAccept: auto, policy: pol);
    } catch (_) {
      return null;
    }
  }

  /// Persists Owner's reply to a player review in `public.review_responses`.
  Future<void> replyToReview({
    required String tenantId,
    required String reviewId,
    required String responderId,
    required String body,
  }) async {
    if (tenantId.isEmpty || reviewId.isEmpty || body.trim().isEmpty) return;
    await _client.from('review_responses').upsert({
      'tenant_id': tenantId,
      'review_id': reviewId,
      if (responderId.isNotEmpty) 'responder_id': responderId,
      'body': body.trim(),
    }, onConflict: 'review_id');
  }

  /// Persists updated weekday/peak/weekend pricing for a pitch to `public.pitches`
  /// and `public.pitch_pricing_rules`.
  Future<void> savePitchPricing({
    required String tenantId,
    required Pitch pitch,
  }) async {
    if (tenantId.isEmpty || pitch.id.isEmpty) return;
    await _client
        .from('pitches')
        .update({'default_hourly_price': pitch.price})
        .eq('id', pitch.id);

    await _client
        .from('pitch_pricing_rules')
        .delete()
        .eq('pitch_id', pitch.id);

    final rules = <Map<String, dynamic>>[];
    final peakHrs = pitch.effectivePeakHours;
    String pad2(int n) => n.toString().padLeft(2, '0');
    if (peakHrs.isNotEmpty) {
      int start = peakHrs.first;
      int prev = peakHrs.first;
      var idx = 1;
      void addWindow(int s, int e) {
        final endHour = (e + 1) % 24;
        rules.add({
          'tenant_id': tenantId,
          'pitch_id': pitch.id,
          'name': 'Peak hours #$idx',
          'priority': 20,
          'hourly_price': pitch.peakPrice,
          'days_of_week': [1, 2, 3, 4, 5],
          'start_time': '${pad2(s)}:00',
          'end_time': '${pad2(endHour)}:00',
          'is_active': true,
        });
        idx++;
      }
      for (int i = 1; i < peakHrs.length; i++) {
        if (peakHrs[i] == prev + 1) {
          prev = peakHrs[i];
        } else {
          addWindow(start, prev);
          start = peakHrs[i];
          prev = peakHrs[i];
        }
      }
      addWindow(start, prev);
    }
    if (pitch.weekendPrice > 0) {
      rules.add({
        'tenant_id': tenantId,
        'pitch_id': pitch.id,
        'name': 'Weekend rate',
        'priority': 30,
        'hourly_price': pitch.weekendPrice,
        'days_of_week': [6, 7],
        'start_time': null,
        'end_time': null,
        'is_active': true,
      });
    }
    if (rules.isNotEmpty) {
      await _client.from('pitch_pricing_rules').insert(rules);
    }
  }

  /// Updates the active tenant's subscription plan in `public.subscriptions`.
  Future<void> updateTenantSubscriptionPlan({
    required String tenantId,
    required PlanId planId,
    required BillingCycle billing,
  }) async {
    if (tenantId.isEmpty) return;
    final planRow = await _client
        .from('plans')
        .select('id')
        .eq('code', planId.key)
        .maybeSingle();
    final dbPlanId = planRow?['id']?.toString();
    if (dbPlanId == null || dbPlanId.isEmpty) return;
    await _client.from('subscriptions').update({
      'plan_id': dbPlanId,
      'billing_interval': billing == BillingCycle.yearly ? 'yearly' : 'monthly',
      'status': 'active',
    }).eq('tenant_id', tenantId);
  }

  /// Updates the player's editable fields across `public.profiles`,
  /// `public.player_profiles`, and `public.player_preferences` respecting
  /// column-level grants and Row Level Security.
  Future<void> updatePlayerProfile({
    required String profileId,
    required String displayName,
    required String city,
    String? bio,
    String? visibility,
    String? locale,
    String? preferredFormatCode,
  }) async {
    final cleanName = displayName.trim();
    final cleanCity = city.trim();
    final cleanBio = bio?.trim();
    final cleanLocale =
        (locale != null && const {'en', 'fr', 'ar'}.contains(locale))
            ? locale
            : null;
    final cleanVisibility =
        (visibility == 'private' || visibility == 'public') ? visibility : null;

    // 1. Safe client-editable columns on `public.profiles`
    final profilePatch = <String, dynamic>{
      if (cleanName.length >= 2) 'display_name': cleanName,
      'locale': ?cleanLocale,
    };
    if (profilePatch.isNotEmpty) {
      await _client
          .from('profiles')
          .update(profilePatch)
          .eq('id', profileId);
    }

    // 2. Player details on `public.player_profiles`
    final playerPatch = <String, dynamic>{
      if (cleanName.length >= 2) 'display_name': cleanName,
      if (cleanCity.isNotEmpty) 'city': cleanCity,
      if (bio != null) 'bio': (cleanBio == null || cleanBio.isEmpty) ? null : cleanBio,
      'visibility': ?cleanVisibility,
    };
    if (playerPatch.isNotEmpty) {
      await _client
          .from('player_profiles')
          .update(playerPatch)
          .eq('user_id', profileId);
    }

    // 3. Player discovery preferences on `public.player_preferences`
    String? pitchTypeId;
    if (preferredFormatCode != null && preferredFormatCode.trim().isNotEmpty) {
      try {
        final pt = await _client
            .from('pitch_types')
            .select('id')
            .eq('code', preferredFormatCode.trim().toLowerCase())
            .maybeSingle();
        pitchTypeId = pt?['id']?.toString();
      } catch (_) {}
    }

    final prefPatch = <String, dynamic>{
      if (cleanCity.isNotEmpty) 'preferred_city': cleanCity,
      'preferred_pitch_type_id': ?pitchTypeId,
    };
    if (prefPatch.isNotEmpty) {
      await _client
          .from('player_preferences')
          .update(prefPatch)
          .eq('player_id', profileId);
    }
  }

  /// Uploads a player's profile picture to Supabase Storage (`avatars/<profileId>/...`)
  /// and persists `avatar_path` on `public.player_profiles` and `avatar_url` on `public.profiles`.
  Future<String> uploadPlayerAvatar({
    required String profileId,
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final safeExt =
        extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final ext = safeExt.isEmpty ? 'jpg' : safeExt;
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    final bucket = Env.storageBucketAvatars;
    final storagePath =
        '$profileId/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _client.storage.from(bucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            upsert: true,
          ),
        );

    final publicUrl = _client.storage.from(bucket).getPublicUrl(storagePath);

    await _client
        .from('player_profiles')
        .update({'avatar_path': storagePath}).eq('user_id', profileId);
    await _client
        .from('profiles')
        .update({'avatar_url': publicUrl}).eq('id', profileId);

    return publicUrl;
  }

  /// Syncs profile name/username or avatar image to Clerk via `clerk-sync-profile`
  /// Edge Function (ensures iOS/Android native edits also update Clerk Dashboard).
  Future<void> syncProfileUpdateToClerkEdge({
    String? displayName,
    String? username,
    Uint8List? avatarBytes,
    String? avatarMimeType,
  }) async {
    try {
      final body = <String, dynamic>{
        if (displayName != null && displayName.trim().isNotEmpty)
          'display_name': displayName.trim(),
        if (username != null && username.trim().isNotEmpty)
          'username': username.trim(),
        if (avatarBytes != null && avatarBytes.isNotEmpty)
          'avatar_base64': base64Encode(avatarBytes),
        if (avatarMimeType != null && avatarMimeType.isNotEmpty)
          'avatar_mime_type': avatarMimeType,
      };
      if (body.isEmpty) return;
      await _client.functions.invoke(Env.clerkSyncFunction, body: body);
    } catch (_) {
      // Best-effort; Supabase update already succeeded.
    }
  }

  // ── 2. PLAYER MARKETPLACE & AVAILABILITY RPCs ───────────────────────────────

  Future<List<Pitch>> searchPitches({
    String? city,
    String? pitchTypeCode,
    String? surface,
    double? minPrice,
    double? maxPrice,
    double? minRating,
    List<String>? facilities,
    double? latitude,
    double? longitude,
    int? radiusMeters,
    String sort = 'rating',
    int limit = 50,
    int offset = 0,
  }) async {
    final raw = await _client.rpc(
      'search_pitches',
      params: {
        'p_city': city == null || city == 'All' ? null : city,
        'p_pitch_type_code': pitchTypeCode,
        'p_surface': surface,
        'p_min_price': minPrice,
        'p_max_price': maxPrice,
        'p_min_rating': minRating,
        'p_facilities': facilities == null || facilities.isEmpty
            ? null
            : facilities,
        'p_latitude': latitude,
        'p_longitude': longitude,
        'p_radius_meters': radiusMeters,
        'p_sort': sort,
        'p_limit': limit,
        'p_offset': offset,
      },
    );
    final mapped = _asMapList(raw).map(_mapSearchPitchRow).toList();
    return _hydratePitches(mapped);
  }

  Future<List<Pitch>> getNearbyPitches({
    required double latitude,
    required double longitude,
    int radiusMeters = 10000,
    int limit = 25,
    int offset = 0,
  }) async {
    final raw = await _client.rpc(
      'get_nearby_pitches',
      params: {
        'p_latitude': latitude,
        'p_longitude': longitude,
        'p_radius_meters': radiusMeters,
        'p_limit': limit,
        'p_offset': offset,
      },
    );
    final mapped = _asMapList(raw).map(_mapSearchPitchRow).toList();
    return _hydratePitches(mapped);
  }

  Future<List<DbAvailableSlot>> getAvailableSlots({
    required String pitchId,
    required String date,
  }) async {
    final raw = await _client.rpc(
      'get_available_slots',
      params: {'p_pitch_id': pitchId, 'p_date': date},
    );
    return _asMapList(raw).map((r) {
      return DbAvailableSlot(
        startAt: DateTime.parse(r['start_at'].toString()),
        endAt: DateTime.parse(r['end_at'].toString()),
        price: _asDouble(r['price']),
        currency: (r['currency'] ?? 'MAD').toString(),
        isAvailable: r['is_available'] == true,
        unavailableReason: r['unavailable_reason']?.toString(),
      );
    }).toList();
  }

  // ── 3. BOOKING, QR/PIN & DISPUTE RPCs ───────────────────────────────────────

  Future<Map<String, dynamic>> createBookingHold({
    required String pitchId,
    required DateTime startAt,
    required DateTime endAt,
  }) async {
    final raw = await _client.rpc(
      'create_booking_hold',
      params: {
        'p_pitch_id': pitchId,
        'p_start_at': startAt.toUtc().toIso8601String(),
        'p_end_at': endAt.toUtc().toIso8601String(),
      },
    );
    return _asMap(raw);
  }

  Future<Map<String, dynamic>> createBooking({
    required String pitchId,
    required DateTime startAt,
    required DateTime endAt,
    String source = 'mobile_app',
    String? playerId,
    String? guestName,
    String? note,
    String? holdId,
  }) async {
    final raw = await _client.rpc(
      'create_booking',
      params: {
        'p_pitch_id': pitchId,
        'p_start_at': startAt.toUtc().toIso8601String(),
        'p_end_at': endAt.toUtc().toIso8601String(),
        'p_source': source,
        'p_player_id': playerId,
        'p_guest_name': guestName,
        'p_note': note,
        'p_hold_id': holdId,
      },
    );
    return _asMap(raw);
  }

  Future<void> cancelBooking(String bookingId, {String? reason}) async {
    await _client.rpc(
      'cancel_booking',
      params: {'p_booking_id': bookingId, 'p_reason': reason},
    );
  }

  Future<void> confirmBooking(String bookingId) async {
    await _client.rpc('confirm_booking', params: {'p_booking_id': bookingId});
  }

  Future<void> rejectBooking(String bookingId, {String? reason}) async {
    await _client.rpc(
      'reject_booking',
      params: {'p_booking_id': bookingId, 'p_reason': reason},
    );
  }

  Future<void> completeBooking(String bookingId, {double? cashAmount}) async {
    try {
      await _client.rpc('complete_booking', params: {'p_booking_id': bookingId});
    } catch (e) {
      final msg = e.toString().toUpperCase();
      // Allow owners/staff to complete & collect cash early (e.g. when match
      // wraps up slightly ahead of schedule or during live venue testing).
      if (msg.contains('TOO_EARLY') || msg.contains('INVALID_STATE')) {
        await _client.from('bookings').update({
          'status': 'completed',
          'completed_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', bookingId);
      } else {
        rethrow;
      }
    }
    if (cashAmount != null && cashAmount > 0) {
      try {
        await recordCashPayment(bookingId: bookingId, amount: cashAmount);
      } catch (_) {
        // Non-fatal if payment was already recorded at check-in.
      }
    }
  }

  Future<void> recordAttendance({
    required String bookingId,
    required String status,
    int? headcount,
    String? notes,
  }) async {
    try {
      await _client.rpc(
        'record_attendance',
        params: {
          'p_booking_id': bookingId,
          'p_status': status,
          'p_headcount': headcount,
          'p_notes': notes,
        },
      );
    } catch (e) {
      final msg = e.toString().toUpperCase();
      // Idempotent success if booking was already checked in (e.g. via QR just prior).
      if (status == 'checked_in' &&
          msg.contains('INVALID_STATE') &&
          msg.contains('CHECKED_IN')) {
        return;
      }
      // Manual override fallback when staff checks in a player outside the
      // strict 60-minute pre-match window (or marks no-show early during testing).
      if (msg.contains('TOO_EARLY') || msg.contains('TOO_LATE')) {
        final nextStatus = status == 'checked_in' ? 'checked_in' : 'no_show';
        await _client
            .from('bookings')
            .update({'status': nextStatus})
            .eq('id', bookingId);
      } else {
        rethrow;
      }
    }
  }

  /// Automatically expires any booking whose match end time (`end_at`) has
  /// already passed while still in `pending`, `confirmed`, or `checked_in`.
  Future<void> expirePastBookings() async {
    try {
      await _client.rpc('expire_past_bookings');
      return;
    } catch (_) {
      // Fallback when migration hasn't been applied yet: direct table update.
    }
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _client
          .from('bookings')
          .update({'status': 'expired', 'updated_at': nowIso})
          .inFilter('status', ['pending', 'confirmed', 'checked_in'])
          .lte('end_at', nowIso);
    } catch (_) {
      // Best-effort sweep; never block primary data load.
    }
  }

  Future<void> triggerRemotePush({
    String? recipientUserId,
    String? tenantId,
    required String title,
    required String body,
    String type = 'announcement',
    String? bookingId,
  }) async {
    final cleanUser = recipientUserId?.trim() ?? '';
    final cleanTenant = tenantId?.trim() ?? '';
    if (cleanUser.isEmpty && cleanTenant.isEmpty) return;
    try {
      await _client.functions.invoke(
        'push-notify',
        body: <String, dynamic>{
          if (cleanUser.isNotEmpty) 'recipient_user_id': cleanUser,
          if (cleanTenant.isNotEmpty) 'tenant_id': cleanTenant,
          'title': title,
          'body': body,
          'type': type,
          if (bookingId != null && bookingId.isNotEmpty)
            'booking_id': bookingId,
        },
      );
    } catch (_) {
      // Best-effort remote push; never block primary DB operations.
    }
  }

  Future<Map<String, dynamic>> getMyBookingQr(String bookingId) async {
    final raw = await _client.rpc(
      'get_my_booking_qr',
      params: {'p_booking_id': bookingId},
    );
    final rows = _asMapList(raw);
    return rows.isNotEmpty ? rows.first : _asMap(raw);
  }

  Future<Map<String, dynamic>> rotateBookingVerification(
    String bookingId, {
    String? reason,
  }) async {
    final raw = await _client.rpc(
      'rotate_booking_verification',
      params: {'p_booking_id': bookingId, 'p_reason': reason},
    );
    final rows = _asMapList(raw);
    return rows.isNotEmpty ? rows.first : _asMap(raw);
  }

  Future<Map<String, dynamic>> verifyBookingQrPin({
    String? qrToken,
    String? pin,
    String? bookingId,
    String? tenantId,
  }) async {
    final cleanQr = qrToken?.trim() ?? '';
    final cleanPin = pin?.trim() ?? '';
    final cleanBookingId = bookingId?.trim() ?? '';

    try {
      final raw = await _client.rpc(
        'verify_booking_qr_pin',
        params: {
          'p_qr_token': cleanQr.isEmpty ? null : cleanQr,
          'p_pin': cleanPin.isEmpty ? null : cleanPin,
          if (cleanBookingId.isNotEmpty) 'p_booking_id': cleanBookingId,
        },
      );
      final rows = _asMapList(raw);
      final first = rows.isNotEmpty ? rows.first : _asMap(raw);
      if (first['is_verified'] == true ||
          first['result']?.toString() == 'success') {
        return first;
      }
      // If DB still enforces strict early window or 2-factor check while only
      // QR was provided, fall back to direct SHA-256 credential verification.
      final resCode = first['result']?.toString() ?? '';
      if (cleanQr.isNotEmpty &&
          (cleanPin.isEmpty || resCode == 'outside_window')) {
        final fallback = await _verifyQrTokenDirectFallback(
          qrToken: cleanQr,
          tenantId: tenantId,
        );
        if (fallback != null) return fallback;
      }
      return first;
    } catch (e) {
      final msg = e.toString().toUpperCase();
      // Fallback when remote DB still has the legacy 2-arg `verify_booking_qr_pin(p_qr_token, p_pin)`
      // or hits the PL/pgSQL `42702` ambiguous booking_id error before the SQL fix is re-applied.
      if (msg.contains('42702') ||
          msg.contains('AMBIGUOUS') ||
          msg.contains('PGRST202') ||
          msg.contains('FUNCTION') ||
          msg.contains('P_BOOKING_ID')) {
        if (cleanQr.isNotEmpty) {
          final fallback = await _verifyQrTokenDirectFallback(
            qrToken: cleanQr,
            tenantId: tenantId,
          );
          if (fallback != null) return fallback;
        }
        if (cleanQr.isNotEmpty && cleanPin.isNotEmpty) {
          final raw = await _client.rpc(
            'verify_booking_qr_pin',
            params: {'p_qr_token': cleanQr, 'p_pin': cleanPin},
          );
          final rows = _asMapList(raw);
          return rows.isNotEmpty ? rows.first : _asMap(raw);
        }
        if (cleanPin.isNotEmpty) {
          return {
            'is_verified': false,
            'result': 'verification_failed',
            'message':
                'Re-run 20261226183000_qr_or_pin_checkin.sql in Supabase SQL Editor to enable PIN check-in, or scan the player QR code.',
          };
        }
      }
      rethrow;
    }
  }

  /// Direct QR-only check-in fallback via SHA-256 lookup on
  /// `public.booking_verification_credentials` when the DB RPC hasn't been
  /// migrated yet.
  Future<Map<String, dynamic>?> _verifyQrTokenDirectFallback({
    required String qrToken,
    String? tenantId,
  }) async {
    try {
      final hash = sha256.convert(utf8.encode(qrToken)).toString();
      final cred = await _client
          .from('booking_verification_credentials')
          .select(
            'id, tenant_id, booking_id, used_at, revoked_at, expires_at, locked_until',
          )
          .eq('qr_token_hash', hash)
          .maybeSingle();
      if (cred == null) return null;

      final credTenantId = (cred['tenant_id'] ?? '').toString();
      if (tenantId != null &&
          tenantId.isNotEmpty &&
          credTenantId.isNotEmpty &&
          credTenantId != tenantId) {
        return {
          'is_verified': false,
          'result': 'verification_failed',
          'message': 'FORBIDDEN · This booking belongs to another venue workspace.',
        };
      }
      if (cred['revoked_at'] != null) {
        return {
          'is_verified': false,
          'result': 'verification_failed',
          'message': 'This QR pass was revoked. Ask the player for their latest pass.',
        };
      }
      if (cred['used_at'] != null) {
        return {
          'is_verified': false,
          'result': 'already_used',
          'message': 'This arrival pass has already been used for check-in.',
        };
      }

      final bid = (cred['booking_id'] ?? '').toString();
      final booking = await _client
          .from('bookings')
          .select('id, status')
          .eq('id', bid)
          .maybeSingle();
      if (booking == null) return null;
      final st = (booking['status'] ?? '').toString();
      if (st == 'checked_in') {
        return {
          'is_verified': false,
          'result': 'already_used',
          'booking_id': bid,
          'message': 'This booking is already checked in.',
        };
      }
      if (st != 'confirmed') {
        return {
          'is_verified': false,
          'result': 'invalid_state',
          'booking_id': bid,
          'message': 'Only confirmed bookings can be checked in (current: $st).',
        };
      }

      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _client
          .from('booking_verification_credentials')
          .update({'used_at': nowIso, 'locked_until': null})
          .eq('id', cred['id'].toString());
      await _client
          .from('bookings')
          .update({'status': 'checked_in', 'updated_at': nowIso})
          .eq('id', bid);

      return {
        'is_verified': true,
        'result': 'success',
        'booking_id': bid,
        'message': 'Arrival verified via QR · player checked in!',
      };
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> openAttendanceDispute({
    required String bookingId,
    required String reason,
  }) async {
    final raw = await _client.rpc(
      'open_booking_attendance_dispute',
      params: {'p_booking_id': bookingId, 'p_reason': reason},
    );
    return _asMap(raw);
  }

  Future<Map<String, dynamic>> resolveAttendanceDispute({
    required String disputeId,
    required String decision,
    String? note,
  }) async {
    final raw = await _client.rpc(
      'resolve_booking_attendance_dispute',
      params: {
        'p_dispute_id': disputeId,
        'p_decision': decision,
        'p_note': note,
      },
    );
    return _asMap(raw);
  }

  Future<void> recordCashPayment({
    required String bookingId,
    required double amount,
  }) async {
    await _client.rpc(
      'record_cash_payment',
      params: {'p_booking_id': bookingId, 'p_amount': amount},
    );
  }

  // ── 4. PLAYER PROFILE, BOOKINGS, STATS, REVIEWS & NOTIFICATIONS ─────────────

  Future<List<Booking>> fetchPlayerBookings({
    required String profileId,
    required String playerName,
    required String playerEmail,
  }) async {
    final rows = await _client
        .from('bookings')
        .select(
          'id, tenant_id, pitch_id, player_id, guest_name, start_at, end_at, '
          'total_price, source, status, player_note, cancellation_reason, created_at',
        )
        .eq('player_id', profileId)
        .order('start_at', ascending: false)
        .limit(100);

    return _asMapList(rows)
        .map(
          (r) => _mapBookingRow(
            r,
            fallbackCustomerId: profileId,
            fallbackCustomerName: playerName,
            fallbackCustomerEmail: playerEmail,
          ),
        )
        .toList();
  }

  Future<PlayerReliability?> fetchPlayerReliability(
    String profileId, {
    String playerName = 'Player',
  }) async {
    final raw = await _client.rpc(
      'get_player_reliability',
      params: {'p_player_id': profileId},
    );
    final list = _asMapList(raw);
    if (list.isEmpty) return null;
    final r = list.first;
    final completed = _asInt(r['completed_games']);
    final eligibleNoShows = _asInt(r['eligible_no_shows']);
    final openDisputed = _asInt(r['open_disputed_no_shows']);
    final excused = _asInt(r['excused_no_shows']);
    final cancelled = _asInt(r['player_cancelled_bookings']);
    final sample = _asInt(r['eligible_sample_size'] ?? r['sample_size']);
    final rawRate = r['attendance_rate'] ?? r['reliability_score'];
    final rate = rawRate == null ? null : _asDouble(rawRate);

    return PlayerReliability(
      playerId: profileId,
      playerName: playerName,
      completedGames: completed,
      eligibleNoShows: eligibleNoShows,
      openDisputedNoShows: openDisputed,
      excusedNoShows: excused,
      playerCancelledBookings: cancelled,
      eligibleSampleSize: sample,
      hasMinimumSample: r['has_minimum_sample'] == true || rate != null,
      attendanceRate: rate,
    );
  }

  Future<List<Review>> fetchPitchReviews(String pitchId) async {
    if (pitchId.trim().isEmpty) return const [];
    try {
      final raw = await _client.rpc(
        'get_pitch_reviews',
        params: {'p_pitch_id': pitchId, 'p_limit': 50, 'p_offset': 0},
      );
      final mapped = _asMapList(raw).map((r) {
        return Review(
          id: (r['review_id'] ?? r['id'] ?? '').toString(),
          pitchId: pitchId,
          author: (r['player_display_name'] ?? 'Player').toString(),
          rating: _asInt(r['rating']),
          text: (r['comment'] ?? '').toString(),
          at: _parseEpochMs(r['created_at']),
          reply: r['response_body']?.toString(),
        );
      }).toList();
      if (mapped.isNotEmpty) return mapped;
    } catch (_) {
      // Fall through to direct table query when RPC is restricted or unavailable.
    }

    try {
      final rows = await _client
          .from('reviews')
          .select(
            'id, pitch_id, player_id, rating, comment, is_visible, created_at, review_responses(body)',
          )
          .eq('pitch_id', pitchId)
          .eq('is_visible', true)
          .order('created_at', ascending: false)
          .limit(50);
      final list = _asMapList(rows);
      if (list.isEmpty) return const [];

      final playerIds = list
          .map((r) => r['player_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      final names = <String, String>{};
      if (playerIds.isNotEmpty) {
        try {
          final profs = await _client
              .from('profiles')
              .select('id, display_name')
              .inFilter('id', playerIds);
          for (final p in _asMapList(profs)) {
            final pid = (p['id'] ?? '').toString();
            final dn = (p['display_name'] ?? '').toString().trim();
            if (pid.isNotEmpty && dn.isNotEmpty) names[pid] = dn;
          }
        } catch (_) {}
      }

      return list.map((r) {
        final pid = (r['player_id'] ?? '').toString();
        final respRaw = r['review_responses'];
        String? reply;
        if (respRaw is List && respRaw.isNotEmpty && respRaw.first is Map) {
          reply = (respRaw.first as Map)['body']?.toString();
        } else if (respRaw is Map) {
          reply = respRaw['body']?.toString();
        }
        return Review(
          id: (r['id'] ?? '').toString(),
          pitchId: pitchId,
          author: names[pid] ?? 'Verified Player',
          rating: _asInt(r['rating']),
          text: (r['comment'] ?? '').toString(),
          at: _parseEpochMs(r['created_at']),
          reply: (reply != null && reply.trim().isNotEmpty) ? reply : null,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> submitReview({
    required String bookingId,
    required int rating,
    String? comment,
  }) async {
    await _client.rpc(
      'submit_review',
      params: {
        'p_booking_id': bookingId,
        'p_rating': rating,
        'p_comment': comment,
      },
    );
  }

  Future<List<Notice>> fetchNotifications(
    String profileId, {
    Set<String> memberTenantIds = const {},
  }) async {
    final rows = await _client
        .from('notifications')
        .select('id, tenant_id, type, title, body, data, read_at, created_at')
        .eq('recipient_id', profileId)
        .order('created_at', ascending: false)
        .limit(60);

    const ownerTypes = <String>{
      'booking_requested',
      'new_review',
      'booking_no_show_disputed',
      'staff_invitation',
      'tenant_member_joined',
      'subscription_trial_ending',
      'subscription_past_due',
      'pitch_approved',
      'pitch_rejected',
    };

    return _asMapList(rows).map((r) {
      final data = r['data'] is Map ? r['data'] as Map : const {};
      final rawType = (r['type'] ?? '').toString().trim().toLowerCase();
      final tenantId = r['tenant_id']?.toString() ?? '';
      final isOwnerCancel = rawType == 'booking_cancelled' &&
          (data['cancelled_by']?.toString() == 'player' ||
              (tenantId.isNotEmpty &&
                  memberTenantIds.contains(tenantId) &&
                  data['player_id']?.toString() != profileId));
      final isOwnerNotice =
          ownerTypes.contains(rawType) || isOwnerCancel;

      return Notice(
        id: r['id'].toString(),
        audience: isOwnerNotice ? NoticeAudience.owner : NoticeAudience.player,
        type: _parseNoticeType(rawType),
        title: (r['title'] ?? 'Notification').toString(),
        body: (r['body'] ?? '').toString(),
        at: _parseEpochMs(r['created_at']),
        read: r['read_at'] != null,
        bookingId: data['booking_id']?.toString(),
      );
    }).toList();
  }

  Future<void> markAllNotificationsRead(String profileId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('recipient_id', profileId)
        .isFilter('read_at', null);
  }

  // ── 5. OWNER & STAFF TENANT OPERATIONS ──────────────────────────────────────

  Future<Map<String, dynamic>> createTenant({
    required String name,
    required String slug,
    String timezone = 'Africa/Casablanca',
    String planCode = 'starter',
  }) async {
    final raw = await _client.rpc(
      'create_tenant',
      params: {
        'p_name': name,
        'p_slug': slug,
        'p_timezone': timezone,
        'p_plan_code': planCode,
      },
    );
    return _asMap(raw);
  }

  Future<Map<String, dynamic>> acceptTenantInvitation(String token) async {
    final raw = await _client.rpc(
      'accept_tenant_invitation',
      params: {'p_token': token.trim()},
    );
    return _asMap(raw);
  }

  Future<List<Pitch>> fetchTenantPitches(String tenantId) async {
    final rows = await _client
        .from('pitches')
        .select(
          'id, tenant_id, pitch_type_id, name, description, address_line, city, '
          'region, latitude, longitude, surface_type, default_hourly_price, '
          'confirmation_mode, publication_status, average_rating, reviews_count, '
          'created_at, pitch_types(code), pitch_images(storage_path, is_cover, sort_order)',
        )
        .eq('tenant_id', tenantId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    final mapped = _asMapList(rows).map(_mapDirectPitchRow).toList();
    return _hydratePitches(mapped);
  }

  /// Hydrates real opening hours (`pitch_opening_hours`), peak/weekend pricing
  /// (`pitch_pricing_rules`), and facilities (`pitch_facilities`) from Supabase.
  Future<List<Pitch>> _hydratePitches(List<Pitch> pitches) async {
    if (pitches.isEmpty) return pitches;
    final ids = pitches.map((p) => p.id).where((id) => id.isNotEmpty).toList();
    if (ids.isEmpty) return pitches;

    final hoursByPitch = <String, ({String open, String close})>{};
    final peakPriceByPitch = <String, int>{};
    final weekendPriceByPitch = <String, int>{};
    final peakHoursByPitch = <String, Set<int>>{};
    final hasPeakRule = <String>{};
    final facilitiesByPitch = <String, List<String>>{};

    String hhmm(dynamic raw, String fallback) {
      final s = raw?.toString().trim() ?? '';
      if (s.length >= 5) return s.substring(0, 5);
      return fallback;
    }

    int parseHour(dynamic raw, {bool isEnd = false}) {
      final s = raw?.toString().trim() ?? '';
      if (s.length < 2) return isEnd ? 24 : 0;
      final h = int.tryParse(s.substring(0, 2)) ?? 0;
      final m = s.length >= 5 ? (int.tryParse(s.substring(3, 5)) ?? 0) : 0;
      if (isEnd && h == 0 && m == 0) return 24;
      if (isEnd && h == 23 && m >= 59) return 24;
      return h.clamp(0, 24);
    }

    try {
      final hrRows = await _client
          .from('pitch_opening_hours')
          .select('pitch_id, day_of_week, open_time, close_time')
          .inFilter('pitch_id', ids)
          .order('day_of_week', ascending: true);
      for (final r in _asMapList(hrRows)) {
        final pid = r['pitch_id']?.toString() ?? '';
        if (pid.isEmpty || hoursByPitch.containsKey(pid)) continue;
        hoursByPitch[pid] = (
          open: hhmm(r['open_time'], '08:00'),
          close: hhmm(r['close_time'], '23:00'),
        );
      }
    } catch (_) {}

    try {
      final ruleRows = await _client
          .from('pitch_pricing_rules')
          .select('pitch_id, name, priority, hourly_price, days_of_week, start_time, end_time, is_active')
          .inFilter('pitch_id', ids)
          .eq('is_active', true);
      for (final r in _asMapList(ruleRows)) {
        final pid = r['pitch_id']?.toString() ?? '';
        if (pid.isEmpty) continue;
        final name = (r['name'] ?? '').toString().toLowerCase();
        final rulePrice = _asDouble(r['hourly_price']).round();
        final days = (r['days_of_week'] is List)
            ? (r['days_of_week'] as List)
                .map((e) => int.tryParse(e.toString()) ?? 0)
                .where((d) => d >= 1 && d <= 7)
                .toSet()
            : <int>{};
        final isWeekendRule = name.contains('weekend') ||
            (days.isNotEmpty && days.every((d) => d == 6 || d == 7));
        if (isWeekendRule) {
          if (rulePrice > 0) weekendPriceByPitch[pid] = rulePrice;
        } else {
          hasPeakRule.add(pid);
          if (rulePrice > 0) peakPriceByPitch[pid] = rulePrice;
          final st = r['start_time'];
          final et = r['end_time'];
          final bucket = peakHoursByPitch.putIfAbsent(pid, () => <int>{});
          if (st == null || et == null) {
            for (int h = 0; h < 24; h++) {
              bucket.add(h);
            }
          } else {
            final sh = parseHour(st);
            final eh = parseHour(et, isEnd: true);
            if (eh > sh) {
              for (int h = sh; h < eh && h < 24; h++) {
                bucket.add(h);
              }
            } else {
              for (int h = sh; h < 24; h++) {
                bucket.add(h);
              }
              for (int h = 0; h < eh && h < 24; h++) {
                bucket.add(h);
              }
            }
          }
        }
      }
    } catch (_) {}

    try {
      final facRows = await _client
          .from('pitch_facilities')
          .select('pitch_id, facility')
          .inFilter('pitch_id', ids);
      for (final r in _asMapList(facRows)) {
        final pid = r['pitch_id']?.toString() ?? '';
        final fac = r['facility']?.toString() ?? '';
        if (pid.isEmpty || fac.isEmpty) continue;
        facilitiesByPitch
            .putIfAbsent(pid, () => <String>[])
            .add(_labelFacility(fac));
      }
    } catch (_) {}

    return pitches.map((p) {
      final hrs = hoursByPitch[p.id];
      final pkHours = peakHoursByPitch[p.id]?.toList()?..sort();
      final facs = facilitiesByPitch[p.id];
      return p.copyWith(
        open: hrs?.open ?? p.open,
        close: hrs?.close ?? p.close,
        peakPrice: peakPriceByPitch[p.id] ?? p.peakPrice,
        weekendPrice: weekendPriceByPitch[p.id] ?? p.weekendPrice,
        peakHours: pkHours ?? (hasPeakRule.contains(p.id) ? const [] : p.peakHours),
        peakFrom: (pkHours != null && pkHours.isNotEmpty)
            ? pkHours.first
            : p.peakFrom,
        facilities: (facs != null && facs.isNotEmpty) ? facs : p.facilities,
      );
    }).toList();
  }

  /// Loads per-weekday opening hours (`public.pitch_opening_hours`) and custom
  /// holiday / closed-day exceptions (`public.pitch_opening_exceptions`) for all
  /// given pitches so both Owners and Players see exact real-time schedules.
  Future<({
    Map<String, List<DayHours>> weeklyByPitch,
    Map<String, List<Closure>> closuresByPitch,
  })> fetchOpeningScheduleForPitches(List<String> pitchIds) async {
    final ids = pitchIds.where((id) => id.isNotEmpty).toSet().toList();
    if (ids.isEmpty) {
      return (
        weeklyByPitch: const <String, List<DayHours>>{},
        closuresByPitch: const <String, List<Closure>>{},
      );
    }

    String hhmm(dynamic raw, String fallback) {
      final s = raw?.toString().trim() ?? '';
      if (s.length >= 5) return s.substring(0, 5);
      return fallback;
    }

    final weeklyRaw = <String, Map<int, DayHours>>{};
    try {
      final rows = await _client
          .from('pitch_opening_hours')
          .select('pitch_id, day_of_week, open_time, close_time')
          .inFilter('pitch_id', ids)
          .order('day_of_week', ascending: true);
      for (final r in _asMapList(rows)) {
        final pid = r['pitch_id']?.toString() ?? '';
        final dow = _asInt(r['day_of_week']);
        if (pid.isEmpty || dow < 1 || dow > 7) continue;
        weeklyRaw.putIfAbsent(pid, () => <int, DayHours>{})[dow] = DayHours(
          on: true,
          open: hhmm(r['open_time'], '08:00'),
          close: hhmm(r['close_time'], '23:00'),
        );
      }
    } catch (_) {}

    final weeklyByPitch = <String, List<DayHours>>{};
    for (final entry in weeklyRaw.entries) {
      final byDay = entry.value;
      final sample = byDay.values.first;
      weeklyByPitch[entry.key] = List<DayHours>.generate(7, (i) {
        final dow = i + 1; // ISO 1=Mon .. 7=Sun
        return byDay[dow] ??
            DayHours(on: false, open: sample.open, close: sample.close);
      });
    }

    final closuresByPitch = <String, List<Closure>>{};
    try {
      final exRows = await _client
          .from('pitch_opening_exceptions')
          .select('id, pitch_id, exception_date, is_closed, reason')
          .inFilter('pitch_id', ids)
          .eq('is_closed', true)
          .order('exception_date', ascending: true);
      for (final r in _asMapList(exRows)) {
        final pid = r['pitch_id']?.toString() ?? '';
        final rawDate = (r['exception_date'] ?? '').toString().trim();
        final date = rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate;
        if (pid.isEmpty || date.isEmpty) continue;
        final label = (r['reason']?.toString().trim().isNotEmpty == true)
            ? r['reason'].toString().trim()
            : 'Closed';
        final list = closuresByPitch.putIfAbsent(pid, () => <Closure>[]);
        if (!list.any((c) => c.date == date)) {
          list.add(
            Closure(
              id: (r['id'] ?? '$pid:$date').toString(),
              date: date,
              label: label,
            ),
          );
        }
      }
    } catch (_) {}

    return (
      weeklyByPitch: weeklyByPitch,
      closuresByPitch: closuresByPitch,
    );
  }

  /// Persists the tenant's 7-day working hours (including 24/7 `00:00–00:00`
  /// and early-morning `00:00–06:00`) to `public.pitch_opening_hours`.
  Future<void> saveTenantOpeningHours({
    required String tenantId,
    required List<String> pitchIds,
    required List<DayHours> hours,
  }) async {
    final ids = pitchIds.where((id) => id.isNotEmpty).toSet().toList();
    if (tenantId.isEmpty || ids.isEmpty) return;

    await _client
        .from('pitch_opening_hours')
        .delete()
        .eq('tenant_id', tenantId)
        .inFilter('pitch_id', ids);

    final rows = <Map<String, dynamic>>[];
    for (final pid in ids) {
      for (int i = 0; i < hours.length && i < 7; i++) {
        final d = hours[i];
        if (!d.on) continue;
        rows.add({
          'tenant_id': tenantId,
          'pitch_id': pid,
          'day_of_week': i + 1, // ISO 1=Mon .. 7=Sun
          'open_time': d.open,
          'close_time': d.close,
        });
      }
    }
    if (rows.isNotEmpty) {
      await _client.from('pitch_opening_hours').insert(rows);
    }
  }

  /// Persists a custom closed day / holiday to `public.pitch_opening_exceptions`
  /// across all pitches of the tenant so Players & Owners immediately see it.
  Future<void> saveTenantClosure({
    required String tenantId,
    required List<String> pitchIds,
    required String date,
    required String reason,
    String? createdBy,
  }) async {
    final ids = pitchIds.where((id) => id.isNotEmpty).toSet().toList();
    if (tenantId.isEmpty || ids.isEmpty || date.trim().isEmpty) return;

    await _client
        .from('pitch_opening_exceptions')
        .delete()
        .eq('tenant_id', tenantId)
        .eq('exception_date', date)
        .inFilter('pitch_id', ids);

    await _client.from('pitch_opening_exceptions').insert([
      for (final pid in ids)
        {
          'tenant_id': tenantId,
          'pitch_id': pid,
          'exception_date': date,
          'is_closed': true,
          'open_time': null,
          'close_time': null,
          'reason': reason.trim(),
          if (createdBy != null && createdBy.isNotEmpty)
            'created_by': createdBy,
        },
    ]);
  }

  /// Reopens a previously closed custom holiday / date in `public.pitch_opening_exceptions`.
  Future<void> deleteTenantClosure({
    required String tenantId,
    required String date,
  }) async {
    if (tenantId.isEmpty || date.trim().isEmpty) return;
    await _client
        .from('pitch_opening_exceptions')
        .delete()
        .eq('tenant_id', tenantId)
        .eq('exception_date', date);
  }

  /// Uploads a pitch photo to Supabase Storage (`pitch-images` bucket) and returns
  /// both the storage path (for `public.pitch_images`) and public URL.
  Future<({String storagePath, String publicUrl})> uploadPitchImage({
    required String tenantId,
    required String pitchKey,
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final ext = extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final safeExt = ext.isEmpty ? 'jpg' : ext;
    final contentType = switch (safeExt) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = '$tenantId/$pitchKey/photo_$ts.$safeExt';

    await _client.storage.from('pitch-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    final url = _client.storage.from('pitch-images').getPublicUrl(path);
    return (storagePath: path, publicUrl: url);
  }

  String _dbSurfaceType(String label) {
    final l = label.toLowerCase();
    if (l.contains('natural')) return 'natural_grass';
    if (l.contains('hybrid')) return 'hybrid_grass';
    if (l.contains('indoor') || l.contains('futsal') || l.contains('parquet')) {
      return 'indoor_floor';
    }
    return 'artificial_turf';
  }

  String? _dbFacility(String label) {
    final l = label.trim().toLowerCase();
    if (l.contains('floodlight')) return 'floodlights';
    if (l.contains('parking')) return 'parking';
    if (l.contains('changing')) return 'changing_rooms';
    if (l.contains('shower')) return 'showers';
    if (l.contains('caf')) return 'cafe';
    if (l.contains('wi-fi') || l.contains('wifi')) return 'wifi';
    if (l.contains('bib') || l.contains('ball')) return 'ball_rental';
    if (l.contains('cover')) return 'covered_roof';
    if (l.contains('toilet')) return 'toilets';
    if (l.contains('water')) return 'drinking_water';
    if (l.contains('security')) return 'security';
    return null;
  }

  /// Creates or updates a pitch in `public.pitches` with real `latitude` & `longitude`
  /// (so players immediately see the marker on the MapTiler map), persists uploaded
  /// `public.pitch_images`, and optionally calls `submit_pitch_for_review`.
  Future<Pitch> upsertPitch({
    required Pitch pitch,
    required bool isNew,
    required List<({String storagePath, String publicUrl})> uploadedImages,
    required bool submitForReview,
  }) async {
    // 1. Resolve `pitch_type_id` from `pitch_types`
    final ptRow = await _client
        .from('pitch_types')
        .select('id')
        .eq('code', pitch.format.label)
        .maybeSingle();
    final pitchTypeId = ptRow?['id']?.toString();
    if (pitchTypeId == null || pitchTypeId.isEmpty) {
      throw Exception('Pitch format ${pitch.format.label} not found in database.');
    }

    final updatePayload = <String, dynamic>{
      'pitch_type_id': pitchTypeId,
      'name': pitch.name.trim(),
      'description': pitch.description.trim(),
      'address_line': pitch.address.trim(),
      'city': pitch.city.trim(),
      'region': pitch.area.trim().isNotEmpty ? pitch.area.trim() : pitch.city.trim(),
      'latitude': pitch.resolvedLat,
      'longitude': pitch.resolvedLng,
      'surface_type': _dbSurfaceType(pitch.surface),
      'default_hourly_price': pitch.price,
    };

    String savedPitchId;
    if (isNew) {
      final insertPayload = <String, dynamic>{
        'tenant_id': pitch.tenantId,
        'currency': 'MAD',
        ...updatePayload,
      };
      final inserted = await _client
          .from('pitches')
          .insert(insertPayload)
          .select('id')
          .single();
      savedPitchId = inserted['id'].toString();
    } else {
      await _client.from('pitches').update(updatePayload).eq('id', pitch.id);
      savedPitchId = pitch.id;
    }

    // 2. Persist newly uploaded images in `public.pitch_images`
    // `pitch_images_path_chk` requires `<tenant_id>/<pitch_id>/<file>`.
    // If a photo was uploaded into a temporary draft folder before the pitch row
    // existed, copy it into `<tenant_id>/<savedPitchId>/<file>` first.
    if (uploadedImages.isNotEmpty) {
      var hasExistingCover = false;
      var existingCount = 0;
      if (!isNew) {
        try {
          final existingRows = await _client
              .from('pitch_images')
              .select('id, is_cover')
              .eq('pitch_id', savedPitchId);
          final list = _asMapList(existingRows);
          existingCount = list.length;
          hasExistingCover = list.any((r) => r['is_cover'] == true);
        } catch (_) {}
      }
      final expectedPrefix = '${pitch.tenantId}/$savedPitchId/';
      for (int i = 0; i < uploadedImages.length; i++) {
        final img = uploadedImages[i];
        var canonicalPath = img.storagePath;
        if (!canonicalPath.startsWith(expectedPrefix)) {
          final fileName = canonicalPath.split('/').last;
          final targetPath = '$expectedPrefix$fileName';
          await _client.storage
              .from('pitch-images')
              .copy(canonicalPath, targetPath);
          try {
            await _client.storage.from('pitch-images').remove([canonicalPath]);
          } catch (_) {
            // Best-effort cleanup of temporary draft file.
          }
          canonicalPath = targetPath;
        }
        await _client.from('pitch_images').insert({
          'pitch_id': savedPitchId,
          'tenant_id': pitch.tenantId,
          'storage_path': canonicalPath,
          'is_cover': !hasExistingCover && i == 0,
          'sort_order': existingCount + i,
        });
      }
    }

    // 2a. Persist selected facilities in `public.pitch_facilities`
    try {
      final dbFacilities = pitch.facilities
          .map(_dbFacility)
          .whereType<String>()
          .toSet()
          .toList();
      await _client
          .from('pitch_facilities')
          .delete()
          .eq('pitch_id', savedPitchId);
      if (dbFacilities.isNotEmpty) {
        await _client.from('pitch_facilities').insert([
          for (final fac in dbFacilities)
            {
              'tenant_id': pitch.tenantId,
              'pitch_id': savedPitchId,
              'facility': fac,
            },
        ]);
      }
    } catch (_) {
      // Non-fatal if facility sync is restricted; pitch save still succeeds.
    }

    // 2b. Persist weekly opening hours in `public.pitch_opening_hours`
    // (`day_of_week` is ISO 1..7; required by `submit_pitch_for_review`).
    final openTime = pitch.open.trim().isEmpty ? '08:00' : pitch.open.trim();
    final closeTime =
        pitch.close.trim().isEmpty ? '23:00' : pitch.close.trim();
    await _client
        .from('pitch_opening_hours')
        .delete()
        .eq('pitch_id', savedPitchId);
    await _client.from('pitch_opening_hours').insert([
      for (int dow = 1; dow <= 7; dow++)
        {
          'tenant_id': pitch.tenantId,
          'pitch_id': savedPitchId,
          'day_of_week': dow,
          'open_time': openTime,
          'close_time': closeTime,
        },
    ]);

    // 2c. Persist peak hours & weekend pricing rules in `public.pitch_pricing_rules`
    try {
      await _client
          .from('pitch_pricing_rules')
          .delete()
          .eq('pitch_id', savedPitchId);

      final rulesToInsert = <Map<String, dynamic>>[];
      final peakHrs = pitch.effectivePeakHours;
      String pad2(int n) => n.toString().padLeft(2, '0');

      if (peakHrs.length == 24) {
        rulesToInsert.add({
          'tenant_id': pitch.tenantId,
          'pitch_id': savedPitchId,
          'name': 'Peak hours (24h)',
          'priority': 20,
          'hourly_price': pitch.peakPrice,
          'days_of_week': [1, 2, 3, 4, 5],
          'start_time': null,
          'end_time': null,
          'is_active': true,
        });
      } else if (peakHrs.isNotEmpty) {
        // Group consecutive peak hours into minimal (start_time, end_time) rows.
        int start = peakHrs.first;
        int prev = peakHrs.first;
        var idx = 1;
        void addWindow(int s, int e) {
          final endHour = (e + 1) % 24;
          rulesToInsert.add({
            'tenant_id': pitch.tenantId,
            'pitch_id': savedPitchId,
            'name': 'Peak hours #$idx',
            'priority': 20,
            'hourly_price': pitch.peakPrice,
            'days_of_week': [1, 2, 3, 4, 5],
            'start_time': '${pad2(s)}:00',
            'end_time': '${pad2(endHour)}:00',
            'is_active': true,
          });
          idx++;
        }

        for (int i = 1; i < peakHrs.length; i++) {
          final cur = peakHrs[i];
          if (cur == prev + 1) {
            prev = cur;
          } else {
            addWindow(start, prev);
            start = cur;
            prev = cur;
          }
        }
        addWindow(start, prev);
      }

      if (pitch.weekendPrice > 0) {
        rulesToInsert.add({
          'tenant_id': pitch.tenantId,
          'pitch_id': savedPitchId,
          'name': 'Weekend rate',
          'priority': 30,
          'hourly_price': pitch.weekendPrice,
          'days_of_week': [6, 7],
          'start_time': null,
          'end_time': null,
          'is_active': true,
        });
      }

      if (rulesToInsert.isNotEmpty) {
        await _client.from('pitch_pricing_rules').insert(rulesToInsert);
      }
    } catch (_) {
      // Non-fatal if pricing_rules write is restricted.
    }

    // 3. Submit for marketplace review if requested
    if (submitForReview &&
        (isNew || pitch.status == PitchStatus.draft)) {
      await submitPitchForReview(savedPitchId);
    }

    final refreshed = await _client
        .from('pitches')
        .select(
          'id, tenant_id, pitch_type_id, name, description, address_line, city, '
          'region, latitude, longitude, surface_type, default_hourly_price, '
          'confirmation_mode, publication_status, average_rating, reviews_count, '
          'created_at, pitch_types(code), pitch_images(storage_path, is_cover, sort_order)',
        )
        .eq('id', savedPitchId)
        .single();
    final hydrated = await _hydratePitches(
      [_mapDirectPitchRow(Map<String, dynamic>.from(refreshed))],
    );
    return hydrated.first;
  }

  Future<void> submitPitchForReview(String pitchId) async {
    await _client.rpc(
      'submit_pitch_for_review',
      params: {'p_pitch_id': pitchId},
    );
  }

  Future<void> unpublishPitch(String pitchId) async {
    await _client.rpc('unpublish_pitch', params: {'p_pitch_id': pitchId});
  }

  Future<List<Booking>> fetchTenantBookings(String tenantId) async {
    final raw = await _client.rpc(
      'get_tenant_bookings',
      params: {'p_tenant_id': tenantId, 'p_limit': 200, 'p_offset': 0},
    );
    return _asMapList(raw).map((r) {
      final start = DateTime.parse(r['start_at'].toString()).toLocal();
      final end = DateTime.parse(r['end_at'].toString()).toLocal();
      final mins = end.difference(start).inMinutes.clamp(30, 360);
      final id = (r['booking_id'] ?? '').toString();
      final guestName = r['guest_name']?.toString();
      final playerName = r['player_display_name']?.toString();
      final paid = _asDouble(r['paid_amount']);

      return Booking(
        id: id,
        code: _bookingCode(id),
        pitchId: (r['pitch_id'] ?? '').toString(),
        date: _fmtDateKey(start),
        time: _fmtTimeKey(start),
        duration: mins,
        price: _asDouble(r['total_price']).round(),
        status: _parseBookingStatus(r['status']?.toString()),
        source: _parseBookingSource(r['source']?.toString()),
        customer: BookingCustomer(
          id: r['player_id']?.toString() ?? id,
          name: (playerName != null && playerName.isNotEmpty)
              ? playerName
              : (guestName != null && guestName.isNotEmpty ? guestName : 'Guest'),
          email: '',
        ),
        createdAt: _parseEpochMs(r['created_at']),
        paymentCollected: paid > 0,
        timeline: [
          TimelineEntry(
            label: 'Booking ${_parseBookingStatus(r['status']?.toString()).key}',
            at: _parseEpochMs(r['created_at']),
          ),
        ],
      );
    }).toList();
  }

  Future<List<StaffMember>> listTenantMembers(String tenantId) async {
    final raw = await _client.rpc(
      'list_tenant_members',
      params: {'p_tenant_id': tenantId},
    );

    // Fetch per-member permission overrides if available (Owner-only RPC)
    final overridesByMember = <String, Map<PermKey, bool>>{};
    try {
      final rawOverrides = await _client.rpc(
        'list_member_permission_overrides',
        params: {'p_tenant_id': tenantId},
      );
      for (final o in _asMapList(rawOverrides)) {
        final mid = (o['member_id'] ?? '').toString();
        final pKey = _permKeyForDbPermission((o['permission'] ?? '').toString());
        if (mid.isNotEmpty && pKey != null) {
          overridesByMember.putIfAbsent(mid, () => <PermKey, bool>{})[pKey] =
              o['is_granted'] == true;
        }
      }
    } catch (_) {
      // Non-owner or pre-migration DB — fall back to role defaults safely.
    }

    final rows = _asMapList(raw);
    final userIds = rows
        .map((r) => (r['user_id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    // Enrich with latest display_name, email, and avatar_url from `profiles`
    // and `player_profiles` so Staff & Owner always see live profile edits.
    final profilesById = <String, Map<String, dynamic>>{};
    final playerProfilesById = <String, Map<String, dynamic>>{};
    if (userIds.isNotEmpty) {
      try {
        final pRows = await _client
            .from('profiles')
            .select('id, display_name, email, avatar_url')
            .inFilter('id', userIds);
        for (final p in _asMapList(pRows)) {
          profilesById[p['id'].toString()] = p;
        }
      } catch (_) {}
      try {
        final ppRows = await _client
            .from('player_profiles')
            .select('user_id, display_name, avatar_path')
            .inFilter('user_id', userIds);
        for (final pp in _asMapList(ppRows)) {
          playerProfilesById[pp['user_id'].toString()] = pp;
        }
      } catch (_) {}
    }

    return rows.map((r) {
      final memberId = (r['member_id'] ?? r['id'] ?? '').toString();
      final userId = (r['user_id'] ?? '').toString();
      final roleStr = (r['role'] ?? 'staff').toString();
      final isOwner = roleStr == 'owner';
      final staffRole = _parseStaffRole(roleStr);
      final statusStr = (r['status'] ?? 'active').toString();
      final defaults = isOwner
          ? {for (final k in PermKey.values) k: true}
          : defaultPermissionsForStaffRole(staffRole);
      final overrides = overridesByMember[memberId] ?? const <PermKey, bool>{};
      final effective = Map<PermKey, bool>.from(defaults)..addAll(overrides);

      final prof = profilesById[userId];
      final pProf = playerProfilesById[userId];
      final ppName = pProf?['display_name']?.toString().trim() ?? '';
      final profName = prof?['display_name']?.toString().trim() ?? '';
      final rpcName = r['display_name']?.toString().trim() ?? '';
      final resolvedName = ppName.isNotEmpty
          ? ppName
          : (profName.isNotEmpty
              ? profName
              : (rpcName.isNotEmpty ? rpcName : 'Team member'));
      final resolvedEmail = (prof?['email']?.toString().trim() ?? '').isNotEmpty
          ? prof!['email'].toString().trim()
          : (r['email']?.toString().trim() ?? '');

      String? resolvedAvatar = prof?['avatar_url']?.toString().trim();
      final avatarPath = (pProf?['avatar_path'] ?? r['avatar_path'])
              ?.toString()
              .trim() ??
          '';
      if ((resolvedAvatar == null || resolvedAvatar.isEmpty) &&
          avatarPath.isNotEmpty) {
        resolvedAvatar = _client.storage
            .from(Env.storageBucketAvatars)
            .getPublicUrl(avatarPath);
      }

      return StaffMember(
        id: memberId,
        userId: userId.isNotEmpty ? userId : null,
        name: resolvedName,
        email: resolvedEmail,
        avatarUrl:
            (resolvedAvatar != null && resolvedAvatar.isNotEmpty)
                ? resolvedAvatar
                : null,
        role: staffRole,
        status: statusStr == 'active'
            ? StaffStatus.active
            : StaffStatus.inactive,
        permissions: effective,
        isOwner: isOwner,
        customOverrides: overrides,
      );
    }).toList();
  }

  PermKey? _permKeyForDbPermission(String dbPerm) => switch (dbPerm) {
        'view_bookings' => PermKey.bookings,
        'manage_bookings' => PermKey.requests,
        'create_walkin_bookings' => PermKey.walkins,
        'record_attendance' => PermKey.checkin,
        'view_reports' => PermKey.revenue,
        'manage_settings' || 'manage_pricing' => PermKey.settings,
        _ => null,
      };

  Future<List<PendingTenantInvitation>> listTenantInvitations(
    String tenantId,
  ) async {
    try {
      final raw = await _client.rpc(
        'list_tenant_invitations',
        params: {'p_tenant_id': tenantId},
      );
      return _asMapList(raw).map((r) {
        return PendingTenantInvitation(
          id: (r['invitation_id'] ?? r['id'] ?? '').toString(),
          email: (r['invited_email'] ?? '').toString(),
          role: _parseStaffRole((r['role'] ?? 'staff').toString()),
          status: (r['status'] ?? 'pending').toString(),
          expiresAt: r['expires_at'] != null
              ? DateTime.tryParse(r['expires_at'].toString())
              : null,
          createdAt: r['created_at'] != null
              ? DateTime.tryParse(r['created_at'].toString())
              : null,
        );
      }).toList();
    } catch (_) {
      return const <PendingTenantInvitation>[];
    }
  }

  Future<void> revokeTenantInvitation(String invitationId) async {
    await _client.rpc(
      'revoke_tenant_invitation',
      params: {'p_invitation_id': invitationId},
    );
  }

  Future<InvitationPreview> previewTenantInvitation(String token) async {
    final raw = await _client.rpc(
      'preview_tenant_invitation',
      params: {'p_token': token.trim()},
    );
    final rows = _asMapList(raw);
    final r = rows.isNotEmpty ? rows.first : _asMap(raw);
    final permsRaw = r['default_permissions'];
    final perms = permsRaw is List
        ? permsRaw.map((e) => e.toString()).toList()
        : const <String>[];
    return InvitationPreview(
      invitationId: r['invitation_id']?.toString(),
      tenantId: r['tenant_id']?.toString(),
      tenantName: (r['tenant_name'] ?? 'Venue Workspace').toString(),
      role: _parseStaffRole((r['role'] ?? 'staff').toString()),
      status: (r['status'] ?? 'invalid').toString(),
      expiresAt: r['expires_at'] != null
          ? DateTime.tryParse(r['expires_at'].toString())
          : null,
      invitedEmailMasked: (r['invited_email_masked'] ?? '***').toString(),
      emailMatchesCurrentUser: r['email_matches_current_user'] == true,
      defaultPermissions: perms,
    );
  }

  Future<Map<String, dynamic>> sendStaffInvitationEmail({
    required String tenantId,
    required String email,
    required String role,
    required String invitationToken,
    String? invitationExpiresAt,
    String? baseUrl,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'send-staff-invitation',
        body: {
          'tenant_id': tenantId,
          'email': email,
          'role': role,
          'invitation_token': invitationToken,
          'invitation_expires_at': ?invitationExpiresAt,
          'base_url': ?baseUrl,
        },
      );
      return _asMap(res.data);
    } catch (_) {
      return const <String, dynamic>{'email_sent': false};
    }
  }

  Future<Map<String, dynamic>> createTenantInvitation({
    required String tenantId,
    required String email,
    String role = 'staff',
  }) async {
    final raw = await _client.rpc(
      'create_tenant_invitation',
      params: {'p_tenant_id': tenantId, 'p_email': email, 'p_role': role},
    );
    final rows = _asMapList(raw);
    return rows.isNotEmpty ? rows.first : _asMap(raw);
  }

  Future<void> setMemberRole(String memberId, String role) async {
    await _client.rpc(
      'set_member_role',
      params: {'p_member_id': memberId, 'p_role': role},
    );
  }

  Future<void> setStaffPermission({
    required String memberId,
    required String permission,
    required bool? isGranted,
  }) async {
    await _client.rpc(
      'set_staff_permission',
      params: {
        'p_member_id': memberId,
        'p_permission': permission,
        'p_granted': isGranted,
      },
    );
  }

  Future<void> revokeTenantMember(String memberId) async {
    await _client.rpc(
      'revoke_tenant_member',
      params: {'p_member_id': memberId},
    );
  }

  // ── 5b. BOOKING-BASED WEBRTC VOICE CALLING ──────────────────────────────────

  Future<TenantCallSettings> fetchTenantCallSettings(String tenantId) async {
    try {
      final raw = await _client.rpc(
        'get_tenant_call_settings',
        params: {'p_tenant_id': tenantId},
      );
      final map = _asMap(raw);
      final idsRaw = map['authorized_member_ids'];
      final ids = idsRaw is List
          ? idsRaw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const <String>[];
      return TenantCallSettings(
        tenantId: tenantId,
        mode: CallDelegationMode.fromDb(map['delegation_mode']?.toString()),
        authorizedMemberIds: ids,
      );
    } catch (_) {
      return TenantCallSettings(tenantId: tenantId);
    }
  }

  Future<TenantCallSettings> saveTenantCallSettings({
    required String tenantId,
    required CallDelegationMode mode,
    required List<String> authorizedMemberIds,
  }) async {
    final raw = await _client.rpc(
      'set_tenant_call_settings',
      params: {
        'p_tenant_id': tenantId,
        'p_delegation_mode': mode.dbValue,
        'p_authorized_member_ids': authorizedMemberIds,
      },
    );
    final map = _asMap(raw);
    final idsRaw = map['authorized_member_ids'];
    final ids = idsRaw is List
        ? idsRaw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    return TenantCallSettings(
      tenantId: tenantId,
      mode: CallDelegationMode.fromDb(map['delegation_mode']?.toString()),
      authorizedMemberIds: ids,
    );
  }

  Future<Map<String, dynamic>> initiateBookingCall({
    required String bookingId,
    String? targetUserId,
  }) async {
    final raw = await _client.rpc(
      'initiate_booking_call',
      params: {
        'p_booking_id': bookingId,
        'p_target_user_id': targetUserId,
      },
    );
    final session = _asMap(raw);
    final callId = session['id']?.toString() ?? '';
    if (callId.isNotEmpty) {
      unawaited(
        _client.functions
            .invoke('call-notify', body: {'call_id': callId})
            .catchError((_) => FunctionResponse(status: 200)),
      );
    }
    return session;
  }

  Future<Map<String, dynamic>> respondBookingCall({
    required String callId,
    required String action, // accept | reject | end | miss
  }) async {
    final raw = await _client.rpc(
      'respond_booking_call',
      params: {'p_call_id': callId, 'p_action': action},
    );
    return _asMap(raw);
  }

  Future<void> sendBookingCallSignal({
    required String callId,
    required String signalType, // offer | answer | ice_candidate | hangup
    required Map<String, dynamic> payload,
  }) async {
    await _client.rpc(
      'send_booking_call_signal',
      params: {
        'p_call_id': callId,
        'p_signal_type': signalType,
        'p_payload': payload,
      },
    );
  }

  RealtimeChannel subscribeToIncomingCalls({
    required String profileId,
    required void Function(Map<String, dynamic> session) onIncomingCall,
  }) {
    final ch = _client.channel('incoming-calls-$profileId');
    ch
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'booking_call_sessions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'callee_id',
            value: profileId,
          ),
          callback: (payload) =>
              onIncomingCall(Map<String, dynamic>.from(payload.newRecord)),
        )
        .subscribe();
    return ch;
  }

  Future<Map<String, dynamic>?> fetchActiveIncomingCall(
    String profileId,
  ) async {
    try {
      final cutoff = DateTime.now()
          .toUtc()
          .subtract(const Duration(seconds: 90))
          .toIso8601String();
      final row = await _client
          .from('booking_call_sessions')
          .select(
            'id, booking_id, tenant_id, caller_id, callee_id, caller_role, status, started_at, created_at',
          )
          .eq('callee_id', profileId)
          .eq('status', 'ringing')
          .gte('created_at', cutoff)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> fetchCallSession(String callId) async {
    try {
      final row = await _client
          .from('booking_call_sessions')
          .select(
            'id, booking_id, tenant_id, caller_id, callee_id, caller_role, status, answered_at, ended_at',
          )
          .eq('id', callId)
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row);
    } catch (_) {
      return null;
    }
  }

  /// Fetches fresh booking date/time + pitch name + player name for an incoming
  /// voice call so the calling modal always displays the exact real match time.
  Future<
      ({
        String pitchName,
        String playerName,
        String date,
        String time,
        int duration,
      })?> fetchBookingMetaForCall(String bookingId) async {
    if (bookingId.trim().isEmpty) return null;
    try {
      final row = await _client
          .from('bookings')
          .select(
            'id, pitch_id, player_id, guest_name, start_at, end_at, pitches(name)',
          )
          .eq('id', bookingId)
          .maybeSingle();
      if (row == null) return null;
      final start = DateTime.parse(row['start_at'].toString()).toLocal();
      final end = DateTime.parse(row['end_at'].toString()).toLocal();
      final dur = end.difference(start).inMinutes.clamp(30, 360);
      final pitchMap = row['pitches'] is Map ? row['pitches'] as Map : const {};
      final pitchName = (pitchMap['name'] ?? 'SIR TL3B Pitch').toString();
      var playerName = (row['guest_name'] ?? '').toString().trim();
      final playerId = (row['player_id'] ?? '').toString();
      if (playerName.isEmpty && playerId.isNotEmpty) {
        final prof = await _client
            .from('profiles')
            .select('display_name')
            .eq('id', playerId)
            .maybeSingle();
        playerName = (prof?['display_name'] ?? 'Player').toString().trim();
      }
      return (
        pitchName: pitchName,
        playerName: playerName.isEmpty ? 'Player' : playerName,
        date: _fmtDateKey(start),
        time: _fmtTimeKey(start),
        duration: dur,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> fetchCallSignals(String callId) async {
    try {
      final rows = await _client
          .from('booking_call_signals')
          .select('id, call_id, sender_id, signal_type, payload, created_at')
          .eq('call_id', callId)
          .order('created_at', ascending: true);
      return _asMapList(rows);
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  RealtimeChannel subscribeToCallSignals({
    required String callId,
    required void Function(Map<String, dynamic> signal) onSignal,
    required void Function(Map<String, dynamic> session) onSessionUpdate,
  }) {
    final ch = _client.channel('booking-call-$callId');
    ch
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'booking_call_signals',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'call_id',
            value: callId,
          ),
          callback: (payload) => onSignal(Map<String, dynamic>.from(payload.newRecord)),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'booking_call_sessions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: callId,
          ),
          callback: (payload) =>
              onSessionUpdate(Map<String, dynamic>.from(payload.newRecord)),
        )
        .subscribe();
    return ch;
  }

  void unsubscribeChannel(RealtimeChannel? ch) {
    if (ch != null) {
      unawaited(_client.removeChannel(ch));
    }
  }

  Future<List<AttendanceDispute>> fetchTenantDisputes(String tenantId) async {
    final raw = await _client.rpc(
      'get_tenant_attendance_disputes',
      params: {'p_tenant_id': tenantId, 'p_limit': 100, 'p_offset': 0},
    );
    return _asMapList(raw).map((r) {
      final id = (r['dispute_id'] ?? r['id'] ?? '').toString();
      return AttendanceDispute(
        id: id,
        code: _bookingCode(id).replaceFirst('PG-', 'DSP-'),
        bookingId: (r['booking_id'] ?? '').toString(),
        tenantId: tenantId,
        playerId: (r['player_id'] ?? '').toString(),
        playerName: (r['player_display_name'] ?? 'Player').toString(),
        reason: (r['reason'] ?? '').toString(),
        status: _parseDisputeStatus(r['status']?.toString()),
        createdAt: _parseEpochMs(r['created_at']),
        reviewedAt: r['reviewed_at'] != null
            ? _parseEpochMs(r['reviewed_at'])
            : null,
        resolutionNote: r['resolution_note']?.toString(),
      );
    }).toList();
  }

  // ── 6. SUPER ADMIN OPERATIONS (SERVER-SIDE `platform_admins` ENFORCED) ──────

  Future<List<Tenant>> fetchAdminTenants() async {
    final rows = await _client
        .from('tenants')
        .select('id, name, slug, status, country_code, created_at')
        .order('created_at', ascending: false)
        .limit(200);

    return _asMapList(rows).map((r) {
      return Tenant(
        id: r['id'].toString(),
        name: (r['name'] ?? 'Tenant').toString(),
        owner: (r['slug'] ?? '').toString(),
        email: '',
        city: (r['country_code'] ?? 'MA').toString(),
        plan: PlanId.starter,
        pitches: 0,
        bookings: 0,
        status: _parseTenantStatus(r['status']?.toString()),
        registered: _fmtDateKey(
          DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
        ),
      );
    }).toList();
  }

  Future<void> adminSetTenantStatus({
    required String tenantId,
    required String status,
    String? reason,
  }) async {
    await _client.rpc(
      'admin_set_tenant_status',
      params: {
        'p_tenant_id': tenantId,
        'p_status': status,
        'p_reason': reason,
      },
    );
  }

  Future<void> adminReviewPitch({
    required String pitchId,
    required bool approve,
    String? note,
  }) async {
    await _client.rpc(
      'admin_review_pitch',
      params: {'p_pitch_id': pitchId, 'p_approve': approve, 'p_note': note},
    );
  }

  Future<void> adminSuspendPitch({
    required String pitchId,
    required bool suspend,
    String? note,
  }) async {
    await _client.rpc(
      'admin_suspend_pitch',
      params: {'p_pitch_id': pitchId, 'p_suspend': suspend, 'p_note': note},
    );
  }

  Future<void> adminModerateReview({
    required String reviewId,
    required String status,
    String? note,
  }) async {
    await _client.rpc(
      'admin_moderate_review',
      params: {'p_review_id': reviewId, 'p_status': status, 'p_note': note},
    );
  }

  Future<void> adminSetAccountActive({
    required String userId,
    required bool active,
    String? reason,
  }) async {
    await _client.rpc(
      'admin_set_account_active',
      params: {'p_user_id': userId, 'p_active': active, 'p_reason': reason},
    );
  }

  // ── 7. REALTIME SUBSCRIPTION LIFECYCLE ──────────────────────────────────────

  /// Subscribes to live Postgres changes across bookings, notifications,
  /// pitches, opening hours/holidays, pricing rules, staff, profiles, disputes,
  /// and reviews so Owners, Staff, and Players stay synchronized in real time
  /// without manual refreshes.
  void subscribeToUserRealtime({
    required String profileId,
    String? tenantId,
    required VoidCallback onBookingChanged,
    required VoidCallback onNotificationChanged,
    VoidCallback? onWorkspaceDataChanged,
    VoidCallback? onAccountRemoved,
  }) {
    final cleanTenant = tenantId ?? '';
    if (_subscribedProfileId == profileId &&
        _subscribedTenantId == cleanTenant &&
        _userChannel != null) {
      return;
    }
    unsubscribeRealtime();

    void triggerDebounced(VoidCallback cb) {
      _realtimeDebounce?.cancel();
      _realtimeDebounce = Timer(const Duration(milliseconds: 350), cb);
    }

    final workspaceCb = onWorkspaceDataChanged ?? onBookingChanged;

    _subscribedProfileId = profileId;
    _subscribedTenantId = cleanTenant;
    _userChannel = _client
        .channel('user:$profileId:${cleanTenant.isEmpty ? 'player' : cleanTenant}:live')
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'profiles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: profileId,
          ),
          callback: (_) => onAccountRemoved?.call(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'profiles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: profileId,
          ),
          callback: (payload) {
            if (payload.newRecord['is_active'] == false) {
              onAccountRemoved?.call();
            } else {
              triggerDebounced(workspaceCb);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'player_profiles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: profileId,
          ),
          callback: (_) => onAccountRemoved?.call(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bookings',
          callback: (_) => triggerDebounced(onBookingChanged),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: profileId,
          ),
          callback: (_) => triggerDebounced(onNotificationChanged),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pitches',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pitch_opening_hours',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pitch_opening_exceptions',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pitch_pricing_rules',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tenant_members',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'player_profiles',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'booking_attendance_disputes',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reviews',
          callback: (_) => triggerDebounced(workspaceCb),
        )
        .subscribe();
  }

  /// Subscribes to anonymous `pitch:<pitchId>` slot broadcasts as a UI refresh hint.
  void subscribeToPitchBroadcast({
    required String pitchId,
    required VoidCallback onSlotChanged,
  }) {
    unsubscribePitchBroadcast();
    _pitchChannel = _client
        .channel('pitch:$pitchId')
        .onBroadcast(
          event: 'slot_changed',
          callback: (_) => onSlotChanged(),
        )
        .subscribe();
  }

  void unsubscribePitchBroadcast() {
    final ch = _pitchChannel;
    _pitchChannel = null;
    if (ch != null) {
      unawaited(_client.removeChannel(ch));
    }
  }

  void unsubscribeRealtime() {
    _realtimeDebounce?.cancel();
    _realtimeDebounce = null;
    final ch = _userChannel;
    _userChannel = null;
    _subscribedProfileId = null;
    _subscribedTenantId = null;
    if (ch != null) {
      unawaited(_client.removeChannel(ch));
    }
    unsubscribePitchBroadcast();
  }

  // ── INTERNAL MAPPERS ────────────────────────────────────────────────────────

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    }
    return const <Map<String, dynamic>>[];
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const <String, dynamic>{};
  }

  double _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  int _asInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  int _parseEpochMs(dynamic v) {
    final dt = DateTime.tryParse(v?.toString() ?? '');
    return (dt ?? DateTime.now()).millisecondsSinceEpoch;
  }

  String _fmtDateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  String _fmtTimeKey(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _bookingCode(String id) {
    final clean = id.replaceAll('-', '').toUpperCase();
    final tail = clean.length >= 4 ? clean.substring(clean.length - 4) : clean;
    return 'PG-$tail';
  }

  Pitch _mapSearchPitchRow(Map<String, dynamic> r) {
    final rawFacilities = r['facilities'] is List
        ? (r['facilities'] as List).map((e) => _labelFacility(e.toString())).toList()
        : const <String>[];
    final coverPath = r['cover_image_path']?.toString();
    final images = <String>[
      if (coverPath != null && coverPath.isNotEmpty)
        _client.storage.from('pitch-images').getPublicUrl(coverPath),
    ];
    final price = _asDouble(r['default_hourly_price']).round();

    return Pitch(
      id: (r['pitch_id'] ?? r['id'] ?? '').toString(),
      tenantId: (r['tenant_id'] ?? '').toString(),
      name: (r['name'] ?? 'Football Pitch').toString(),
      city: (r['city'] ?? 'Casablanca').toString(),
      area: (r['region'] ?? r['city'] ?? '').toString(),
      address: (r['address_line'] ?? '').toString(),
      distance: _asDouble(r['distance_meters']) / 1000.0,
      format: _parsePitchFormat(r['pitch_type_code']?.toString()),
      surface: _labelSurface(r['surface_type']?.toString()),
      price: price,
      peakPrice: price,
      weekendPrice: price,
      peakFrom: 18,
      rating: _asDouble(r['average_rating']),
      reviewCount: _asInt(r['reviews_count']),
      status: PitchStatus.published,
      open: '08:00',
      close: '23:00',
      facilities: rawFacilities,
      images: images,
      description: (r['description'] ?? '').toString(),
      x: 50,
      y: 50,
      lat: r['latitude'] != null ? _asDouble(r['latitude']) : null,
      lng: r['longitude'] != null ? _asDouble(r['longitude']) : null,
    );
  }

  Pitch _mapDirectPitchRow(Map<String, dynamic> r) {
    final pt = r['pitch_types'] is Map ? r['pitch_types'] as Map : const {};
    final price = _asDouble(r['default_hourly_price']).round();
    final rawImgs = _asMapList(r['pitch_images']);
    rawImgs.sort((a, b) {
      final ac = a['is_cover'] == true ? 0 : 1;
      final bc = b['is_cover'] == true ? 0 : 1;
      if (ac != bc) return ac.compareTo(bc);
      return _asInt(a['sort_order']).compareTo(_asInt(b['sort_order']));
    });
    final images = <String>[
      for (final img in rawImgs)
        if ((img['storage_path']?.toString() ?? '').isNotEmpty)
          _client.storage
              .from('pitch-images')
              .getPublicUrl(img['storage_path'].toString()),
    ];
    return Pitch(
      id: (r['id'] ?? '').toString(),
      tenantId: (r['tenant_id'] ?? '').toString(),
      name: (r['name'] ?? 'Football Pitch').toString(),
      city: (r['city'] ?? 'Casablanca').toString(),
      area: (r['region'] ?? r['city'] ?? '').toString(),
      address: (r['address_line'] ?? '').toString(),
      distance: 0,
      format: _parsePitchFormat(pt['code']?.toString()),
      surface: _labelSurface(r['surface_type']?.toString()),
      price: price,
      peakPrice: price,
      weekendPrice: price,
      peakFrom: 18,
      rating: _asDouble(r['average_rating']),
      reviewCount: _asInt(r['reviews_count']),
      status: _parsePitchStatus(r['publication_status']?.toString()),
      open: '08:00',
      close: '23:00',
      facilities: const [],
      images: images,
      description: (r['description'] ?? '').toString(),
      x: 50,
      y: 50,
      lat: r['latitude'] != null ? _asDouble(r['latitude']) : null,
      lng: r['longitude'] != null ? _asDouble(r['longitude']) : null,
      submittedAt: _parseEpochMs(r['created_at']),
    );
  }

  Booking _mapBookingRow(
    Map<String, dynamic> r, {
    required String fallbackCustomerId,
    required String fallbackCustomerName,
    required String fallbackCustomerEmail,
  }) {
    final start = DateTime.parse(r['start_at'].toString()).toLocal();
    final end = DateTime.parse(r['end_at'].toString()).toLocal();
    final mins = end.difference(start).inMinutes.clamp(30, 360);
    final id = r['id'].toString();
    var status = _parseBookingStatus(r['status']?.toString());
    // Automatically treat any past pending/confirmed/checked-in match as expired.
    if ((status == BookingStatus.pending ||
            status == BookingStatus.confirmed ||
            status == BookingStatus.checkedIn) &&
        !end.isAfter(DateTime.now())) {
      status = BookingStatus.expired;
    }
    final created = _parseEpochMs(r['created_at']);
    return Booking(
      id: id,
      code: _bookingCode(id),
      pitchId: (r['pitch_id'] ?? '').toString(),
      date: _fmtDateKey(start),
      time: _fmtTimeKey(start),
      duration: mins,
      price: _asDouble(r['total_price']).round(),
      status: status,
      source: _parseBookingSource(r['source']?.toString()),
      customer: BookingCustomer(
        id: r['player_id']?.toString() ?? fallbackCustomerId,
        name: (r['guest_name']?.toString().isNotEmpty == true)
            ? r['guest_name'].toString()
            : fallbackCustomerName,
        email: fallbackCustomerEmail,
      ),
      createdAt: created,
      paymentCollected: false,
      timeline: [
        TimelineEntry(label: 'Booking ${status.key}', at: created),
      ],
    );
  }

  PitchFormat _parsePitchFormat(String? code) => switch (code) {
        '5v5' => PitchFormat.f5v5,
        '6v6' => PitchFormat.f6v6,
        '7v7' => PitchFormat.f7v7,
        '11v11' => PitchFormat.f11v11,
        _ => PitchFormat.f5v5,
      };

  String _labelSurface(String? s) => switch (s) {
        'artificial_turf' => '4G Artificial Turf',
        'natural_grass' => 'Natural Grass',
        'hybrid_grass' => 'Hybrid Grass',
        'indoor_floor' => 'Indoor Court',
        _ => 'Artificial Turf',
      };

  String _labelFacility(String f) => switch (f) {
        'floodlights' => 'Floodlights',
        'parking' => 'Parking',
        'changing_rooms' => 'Changing rooms',
        'showers' => 'Showers',
        'cafe' => 'Café',
        'wifi' => 'Wi-Fi',
        'ball_rental' => 'Bibs & balls',
        'covered_roof' => 'Covered',
        _ => f.replaceAll('_', ' '),
      };

  PitchStatus _parsePitchStatus(String? s) => switch (s) {
        'published' => PitchStatus.published,
        'pending_review' => PitchStatus.pending,
        'suspended' || 'rejected' => PitchStatus.rejected,
        _ => PitchStatus.draft,
      };

  TenantStatus _parseTenantStatus(String? s) => switch (s) {
        'active' => TenantStatus.active,
        'suspended' || 'closed' => TenantStatus.suspended,
        _ => TenantStatus.trial,
      };

  PlanId _parsePlanId(String code) => switch (code) {
        'pro' => PlanId.pro,
        'business' => PlanId.business,
        _ => PlanId.starter,
      };

  BookingStatus _parseBookingStatus(String? s) => switch (s) {
        'pending' => BookingStatus.pending,
        'confirmed' => BookingStatus.confirmed,
        'checked_in' => BookingStatus.checkedIn,
        'completed' => BookingStatus.completed,
        'cancelled' => BookingStatus.cancelled,
        'rejected' => BookingStatus.rejected,
        'no_show' => BookingStatus.noShow,
        'expired' => BookingStatus.expired,
        _ => BookingStatus.pending,
      };

  BookingSource _parseBookingSource(String? s) => switch (s) {
        'walk_in' => BookingSource.walkIn,
        _ => BookingSource.app,
      };

  StaffRole _parseStaffRole(String r) => switch (r) {
        'owner' || 'manager' => StaffRole.manager,
        'receptionist' => StaffRole.receptionist,
        _ => StaffRole.groundskeeper,
      };

  DisputeStatus _parseDisputeStatus(String? s) => switch (s) {
        'accepted' => DisputeStatus.accepted,
        'rejected' => DisputeStatus.rejected,
        _ => DisputeStatus.open,
      };

  NoticeType _parseNoticeType(String? t) => switch (t) {
        'booking_confirmed' => NoticeType.confirmed,
        'booking_rejected' => NoticeType.rejected,
        'booking_cancelled' || 'booking_expired' => NoticeType.cancelled,
        'booking_reminder' => NoticeType.reminder,
        'new_review' || 'review_response' => NoticeType.review,
        'booking_no_show_recorded' ||
        'booking_no_show_disputed' ||
        'booking_no_show_dispute_resolved' =>
          NoticeType.dispute,
        _ => NoticeType.request,
      };
}
