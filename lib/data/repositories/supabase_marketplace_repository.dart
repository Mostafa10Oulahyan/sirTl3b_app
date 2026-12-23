import 'dart:async';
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

  Future<({String? city, String? bio, String visibility, String? preferredFormat})>
      fetchPlayerProfileDetails(String profileId) async {
    String? city;
    String? bio;
    String visibility = 'public';
    String? preferredFormat;
    try {
      final row = await _client
          .from('player_profiles')
          .select('city, bio, visibility')
          .eq('user_id', profileId)
          .maybeSingle();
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
    return _asMapList(raw).map(_mapSearchPitchRow).toList();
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
    return _asMapList(raw).map(_mapSearchPitchRow).toList();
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

  Future<void> completeBooking(String bookingId) async {
    await _client.rpc('complete_booking', params: {'p_booking_id': bookingId});
  }

  Future<void> recordAttendance({
    required String bookingId,
    required String status,
    int? headcount,
    String? notes,
  }) async {
    await _client.rpc(
      'record_attendance',
      params: {
        'p_booking_id': bookingId,
        'p_status': status,
        'p_headcount': headcount,
        'p_notes': notes,
      },
    );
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
    required String qrToken,
    required String pin,
  }) async {
    final raw = await _client.rpc(
      'verify_booking_qr_pin',
      params: {'p_qr_token': qrToken, 'p_pin': pin},
    );
    final rows = _asMapList(raw);
    return rows.isNotEmpty ? rows.first : _asMap(raw);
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
    final raw = await _client.rpc(
      'get_pitch_reviews',
      params: {'p_pitch_id': pitchId, 'p_limit': 50, 'p_offset': 0},
    );
    return _asMapList(raw).map((r) {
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

  Future<List<Notice>> fetchNotifications(String profileId) async {
    final rows = await _client
        .from('notifications')
        .select('id, tenant_id, type, title, body, data, read_at, created_at')
        .eq('recipient_id', profileId)
        .order('created_at', ascending: false)
        .limit(60);

    return _asMapList(rows).map((r) {
      final data = r['data'] is Map ? r['data'] as Map : const {};
      return Notice(
        id: r['id'].toString(),
        audience: r['tenant_id'] != null
            ? NoticeAudience.owner
            : NoticeAudience.player,
        type: _parseNoticeType(r['type']?.toString()),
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

    return _asMapList(rows).map(_mapDirectPitchRow).toList();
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
    if (l.contains('hybrid')) return 'hybrid';
    if (l.contains('indoor')) return 'indoor_synthetic';
    return 'synthetic_turf';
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

    final payload = <String, dynamic>{
      'tenant_id': pitch.tenantId,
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
      'currency_code': 'MAD',
    };

    String savedPitchId;
    if (isNew) {
      final inserted = await _client
          .from('pitches')
          .insert(payload)
          .select('id')
          .single();
      savedPitchId = inserted['id'].toString();
    } else {
      await _client.from('pitches').update(payload).eq('id', pitch.id);
      savedPitchId = pitch.id;
    }

    // 2. Persist newly uploaded images in `public.pitch_images`
    if (uploadedImages.isNotEmpty) {
      for (int i = 0; i < uploadedImages.length; i++) {
        final img = uploadedImages[i];
        await _client.from('pitch_images').insert({
          'pitch_id': savedPitchId,
          'tenant_id': pitch.tenantId,
          'storage_path': img.storagePath,
          'is_cover': isNew && i == 0,
          'sort_order': i,
        });
      }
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
    return _mapDirectPitchRow(Map<String, dynamic>.from(refreshed));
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

    return _asMapList(raw).map((r) {
      final memberId = (r['member_id'] ?? r['id'] ?? '').toString();
      final roleStr = (r['role'] ?? 'staff').toString();
      final isOwner = roleStr == 'owner';
      final staffRole = _parseStaffRole(roleStr);
      final statusStr = (r['status'] ?? 'active').toString();
      final defaults = isOwner
          ? {for (final k in PermKey.values) k: true}
          : defaultPermissionsForStaffRole(staffRole);
      final overrides = overridesByMember[memberId] ?? const <PermKey, bool>{};
      final effective = Map<PermKey, bool>.from(defaults)..addAll(overrides);
      return StaffMember(
        id: memberId,
        name: (r['display_name'] ?? 'Team member').toString(),
        email: (r['email'] ?? '').toString(),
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

  /// Subscribes to `public.bookings` and `public.notifications` changes for the
  /// authenticated user without duplicating channels.
  void subscribeToUserRealtime({
    required String profileId,
    required VoidCallback onBookingChanged,
    required VoidCallback onNotificationChanged,
  }) {
    if (_subscribedProfileId == profileId && _userChannel != null) return;
    unsubscribeRealtime();

    _subscribedProfileId = profileId;
    _userChannel = _client
        .channel('user:$profileId:live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bookings',
          callback: (_) => onBookingChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: profileId,
          ),
          callback: (_) => onNotificationChanged(),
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
    final ch = _userChannel;
    _userChannel = null;
    _subscribedProfileId = null;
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
    final status = _parseBookingStatus(r['status']?.toString());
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
