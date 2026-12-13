/// Generated/typed Dart models mirroring the Supabase PostgreSQL schema
/// (`PLAYGROUND_FULL_DATABASE.sql` + `20261213000100_clerk_twilio_fcm_architecture.sql`).
///
/// Keep field names and nullability synchronized with PostgreSQL column definitions.
library;

class DbProfile {
  const DbProfile({
    required this.id,
    this.clerkUserId,
    this.displayName,
    this.username,
    this.email,
    this.phoneNumber,
    this.avatarUrl,
    this.emailVerifiedAt,
    this.phoneVerifiedAt,
    this.locale = 'fr',
    this.isActive = true,
    this.deactivatedAt,
    this.deactivationReason,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? clerkUserId;
  final String? displayName;
  final String? username;
  final String? email;
  final String? phoneNumber;
  final String? avatarUrl;
  final DateTime? emailVerifiedAt;
  final DateTime? phoneVerifiedAt;
  final String locale;
  final bool isActive;
  final DateTime? deactivatedAt;
  final String? deactivationReason;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get emailVerified => emailVerifiedAt != null;
  bool get phoneVerified => phoneVerifiedAt != null;

  /// Canonical 2x2 Account Access Policy:
  /// Allowed when active AND at least one contact method (email OR phone) is verified.
  bool get accessAllowed => isActive && (emailVerified || phoneVerified);

  DbProfile copyWith({
    String? clerkUserId,
    String? displayName,
    String? username,
    String? email,
    bool clearEmail = false,
    String? phoneNumber,
    bool clearPhone = false,
    String? avatarUrl,
    DateTime? emailVerifiedAt,
    bool clearEmailVerifiedAt = false,
    DateTime? phoneVerifiedAt,
    bool clearPhoneVerifiedAt = false,
    String? locale,
    bool? isActive,
    DateTime? deactivatedAt,
    String? deactivationReason,
    DateTime? updatedAt,
  }) {
    return DbProfile(
      id: id,
      clerkUserId: clerkUserId ?? this.clerkUserId,
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      email: clearEmail ? null : (email ?? this.email),
      phoneNumber: clearPhone ? null : (phoneNumber ?? this.phoneNumber),
      avatarUrl: avatarUrl ?? this.avatarUrl,
      emailVerifiedAt: clearEmailVerifiedAt
          ? null
          : (emailVerifiedAt ?? this.emailVerifiedAt),
      phoneVerifiedAt: clearPhoneVerifiedAt
          ? null
          : (phoneVerifiedAt ?? this.phoneVerifiedAt),
      locale: locale ?? this.locale,
      isActive: isActive ?? this.isActive,
      deactivatedAt: deactivatedAt ?? this.deactivatedAt,
      deactivationReason: deactivationReason ?? this.deactivationReason,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory DbProfile.fromJson(Map<String, dynamic> json) {
    DateTime? parseDt(Object? raw) =>
        raw is String && raw.isNotEmpty ? DateTime.tryParse(raw) : null;

    final now = DateTime.now().toUtc();
    return DbProfile(
      id: (json['id'] ?? json['profile_id'] ?? '').toString(),
      clerkUserId: json['clerk_user_id'] as String?,
      displayName: json['display_name'] as String?,
      username: json['username'] as String?,
      email: json['email'] as String?,
      phoneNumber: json['phone_number'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      emailVerifiedAt: parseDt(json['email_verified_at']),
      phoneVerifiedAt: parseDt(json['phone_verified_at']),
      locale: (json['locale'] as String?) ?? 'fr',
      isActive: (json['is_active'] as bool?) ?? true,
      deactivatedAt: parseDt(json['deactivated_at']),
      deactivationReason: json['deactivation_reason'] as String?,
      createdAt: parseDt(json['created_at']) ?? now,
      updatedAt: parseDt(json['updated_at']) ?? now,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'clerk_user_id': clerkUserId,
        'display_name': displayName,
        'username': username,
        'email': email,
        'phone_number': phoneNumber,
        'avatar_url': avatarUrl,
        'email_verified_at': emailVerifiedAt?.toUtc().toIso8601String(),
        'phone_verified_at': phoneVerifiedAt?.toUtc().toIso8601String(),
        'locale': locale,
        'is_active': isActive,
        'deactivated_at': deactivatedAt?.toUtc().toIso8601String(),
        'deactivation_reason': deactivationReason,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };
}

class DbUserDevice {
  const DbUserDevice({
    required this.id,
    required this.profileId,
    required this.clerkUserId,
    this.fcmToken,
    required this.platform,
    this.deviceName,
    this.isActive = true,
    required this.lastSeenAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String profileId;
  final String clerkUserId;

  /// Note: `fcm_token` is intentionally excluded from client `SELECT` column grants
  /// in PostgreSQL (`user_devices`) so tokens are never readable across queries,
  /// though returned by `register_user_device` to the registering owner.
  final String? fcmToken;
  final String platform; // 'android' | 'ios' | 'web'
  final String? deviceName;
  final bool isActive;
  final DateTime lastSeenAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  DbUserDevice copyWith({
    String? profileId,
    String? clerkUserId,
    String? fcmToken,
    bool clearFcmToken = false,
    String? platform,
    String? deviceName,
    bool? isActive,
    DateTime? lastSeenAt,
    DateTime? updatedAt,
  }) {
    return DbUserDevice(
      id: id,
      profileId: profileId ?? this.profileId,
      clerkUserId: clerkUserId ?? this.clerkUserId,
      fcmToken: clearFcmToken ? null : (fcmToken ?? this.fcmToken),
      platform: platform ?? this.platform,
      deviceName: deviceName ?? this.deviceName,
      isActive: isActive ?? this.isActive,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory DbUserDevice.fromJson(Map<String, dynamic> json) {
    DateTime parseOrNow(Object? raw) =>
        (raw is String ? DateTime.tryParse(raw) : null) ??
        DateTime.now().toUtc();
    return DbUserDevice(
      id: (json['id'] ?? '').toString(),
      profileId: (json['profile_id'] ?? '').toString(),
      clerkUserId: (json['clerk_user_id'] ?? '').toString(),
      fcmToken: json['fcm_token'] as String?,
      platform: (json['platform'] ?? 'android').toString(),
      deviceName: json['device_name'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      lastSeenAt: parseOrNow(json['last_seen_at']),
      createdAt: parseOrNow(json['created_at']),
      updatedAt: parseOrNow(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson({bool includeToken = false}) => {
        'id': id,
        'profile_id': profileId,
        'clerk_user_id': clerkUserId,
        if (includeToken && fcmToken != null) 'fcm_token': fcmToken,
        'platform': platform,
        'device_name': deviceName,
        'is_active': isActive,
        'last_seen_at': lastSeenAt.toUtc().toIso8601String(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };
}

class DbTenant {
  const DbTenant({
    required this.id,
    required this.name,
    required this.slug,
    required this.ownerUserId,
    this.status = 'active',
    this.timezone = 'Africa/Casablanca',
    this.countryCode = 'MA',
    this.defaultCurrency = 'MAD',
    this.logoPath,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String slug;
  final String ownerUserId;
  final String status;
  final String timezone;
  final String countryCode;
  final String defaultCurrency;
  final String? logoPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory DbTenant.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return DbTenant(
      id: json['id'].toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      ownerUserId: (json['owner_user_id'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString(),
      timezone: (json['timezone'] ?? 'Africa/Casablanca').toString(),
      countryCode: (json['country_code'] ?? 'MA').toString(),
      defaultCurrency: (json['default_currency'] ?? 'MAD').toString(),
      logoPath: json['logo_path'] as String?,
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ?? now,
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString()) ?? now,
    );
  }
}

class DbTenantMember {
  const DbTenantMember({
    required this.id,
    required this.tenantId,
    required this.userId,
    required this.role,
    this.status = 'active',
  });

  final String id;
  final String tenantId;
  final String userId;
  final String role; // 'owner' | 'manager' | 'receptionist' | 'staff'
  final String status; // 'active' | 'revoked'

  factory DbTenantMember.fromJson(Map<String, dynamic> json) => DbTenantMember(
        id: (json['id'] ?? json['member_id'] ?? '').toString(),
        tenantId: (json['tenant_id'] ?? '').toString(),
        userId: (json['user_id'] ?? '').toString(),
        role: (json['role'] ?? 'staff').toString(),
        status: (json['status'] ?? 'active').toString(),
      );
}

class DbVerificationCredential {
  const DbVerificationCredential({
    required this.credentialId,
    required this.bookingId,
    this.qrToken,
    this.pin,
    required this.expiresAt,
    required this.checkInOpensAt,
    required this.checkInClosesAt,
  });

  final String credentialId;
  final String bookingId;
  final String? qrToken;
  final String? pin;
  final DateTime expiresAt;
  final DateTime checkInOpensAt;
  final DateTime checkInClosesAt;

  factory DbVerificationCredential.fromJson(Map<String, dynamic> json) =>
      DbVerificationCredential(
        credentialId: (json['credential_id'] ?? json['id'] ?? '').toString(),
        bookingId: (json['booking_id'] ?? '').toString(),
        qrToken: json['qr_token'] as String?,
        pin: json['pin'] as String?,
        expiresAt: DateTime.parse(json['expires_at'].toString()),
        checkInOpensAt: DateTime.parse(json['check_in_opens_at'].toString()),
        checkInClosesAt: DateTime.parse(json['check_in_closes_at'].toString()),
      );
}

class DbAttendanceDispute {
  const DbAttendanceDispute({
    required this.id,
    required this.tenantId,
    required this.bookingId,
    required this.playerId,
    required this.reason,
    required this.status,
    this.reviewedBy,
    this.reviewedAt,
    this.resolutionNote,
    required this.createdAt,
  });

  final String id;
  final String tenantId;
  final String bookingId;
  final String playerId;
  final String reason;
  final String status; // 'open' | 'accepted' | 'rejected'
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? resolutionNote;
  final DateTime createdAt;

  factory DbAttendanceDispute.fromJson(Map<String, dynamic> json) =>
      DbAttendanceDispute(
        id: (json['id'] ?? json['dispute_id'] ?? '').toString(),
        tenantId: (json['tenant_id'] ?? '').toString(),
        bookingId: (json['booking_id'] ?? '').toString(),
        playerId: (json['player_id'] ?? '').toString(),
        reason: (json['reason'] ?? '').toString(),
        status: (json['status'] ?? 'open').toString(),
        reviewedBy: json['reviewed_by'] as String?,
        reviewedAt: json['reviewed_at'] is String
            ? DateTime.tryParse(json['reviewed_at'] as String)
            : null,
        resolutionNote: json['resolution_note'] as String?,
        createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
            DateTime.now().toUtc(),
      );
}

class DbPlayerReliability {
  const DbPlayerReliability({
    required this.playerId,
    required this.completedGames,
    required this.eligibleNoShows,
    required this.openDisputedNoShows,
    required this.excusedNoShows,
    required this.playerCancelledBookings,
    required this.eligibleSampleSize,
    required this.hasMinimumSample,
    this.attendanceRate,
  });

  final String playerId;
  final int completedGames;
  final int eligibleNoShows;
  final int openDisputedNoShows;
  final int excusedNoShows;
  final int playerCancelledBookings;
  final int eligibleSampleSize;
  final bool hasMinimumSample;
  final double? attendanceRate;

  factory DbPlayerReliability.fromJson(Map<String, dynamic> json) =>
      DbPlayerReliability(
        playerId: (json['player_id'] ?? '').toString(),
        completedGames: (json['completed_games'] as num?)?.toInt() ?? 0,
        eligibleNoShows: (json['eligible_no_shows'] as num?)?.toInt() ?? 0,
        openDisputedNoShows:
            (json['open_disputed_no_shows'] as num?)?.toInt() ?? 0,
        excusedNoShows: (json['excused_no_shows'] as num?)?.toInt() ?? 0,
        playerCancelledBookings:
            (json['player_cancelled_bookings'] as num?)?.toInt() ?? 0,
        eligibleSampleSize:
            (json['eligible_sample_size'] as num?)?.toInt() ?? 0,
        hasMinimumSample: (json['has_minimum_sample'] as bool?) ?? false,
        attendanceRate: (json['attendance_rate'] as num?)?.toDouble(),
      );
}
