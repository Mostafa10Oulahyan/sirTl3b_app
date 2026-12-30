enum Role { player, owner, staff, admin }

enum PitchFormat {
  f5v5('5v5'),
  f6v6('6v6'),
  f7v7('7v7'),
  f11v11('11v11');

  const PitchFormat(this.label);
  final String label;

  static PitchFormat fromLabel(String v) => values.firstWhere(
        (e) => e.label == v,
        orElse: () => PitchFormat.f5v5,
      );
}

enum BookingStatus {
  pending('pending'),
  confirmed('confirmed'),
  checkedIn('checked-in'),
  completed('completed'),
  cancelled('cancelled'),
  rejected('rejected'),
  noShow('no-show'),
  expired('expired');

  const BookingStatus(this.key);
  final String key;
}

enum PitchStatus { published, pending, draft, rejected }

enum PlanId {
  starter('starter'),
  pro('pro'),
  business('business');

  const PlanId(this.key);
  final String key;
}

enum NoticeType {
  confirmed,
  rejected,
  reminder,
  cancelled,
  announcement,
  request,
  review,
  checkin,
  dispute,
  passRotated,
}

enum NoticeAudience { player, owner, staff }

enum PermKey {
  bookings,
  requests,
  walkins,
  checkin,
  revenue,
  settings,
}

enum StaffRole {
  manager('Manager'),
  receptionist('Receptionist'),
  groundskeeper('Groundskeeper');

  const StaffRole(this.label);
  final String label;
}

enum StaffStatus { active, inactive, invited }

enum TenantStatus { active, trial, suspended }

enum SlotState { available, booked, pending, blocked, past, closed }

enum BookingSource { app, walkIn }

enum ToastTone { success, error, info }

enum BillingCycle { monthly, yearly }

enum VerificationMethod {
  qrPin('qr-verified', 'QR + PIN verified'),
  manualOverride('manual-override', 'Manual staff check-in');

  const VerificationMethod(this.badgeKey, this.label);
  final String badgeKey;
  final String label;
}

enum VerificationAttemptResult {
  success,
  verificationFailed,
  expired,
  locked,
  alreadyUsed,
  outsideWindow,
  invalidState,
}

enum DisputeStatus {
  open('open', 'Open'),
  accepted('accepted', 'Accepted'),
  rejected('dispute-rejected', 'Rejected');

  const DisputeStatus(this.badgeKey, this.label);
  final String badgeKey;
  final String label;
}

class Pitch {
  final String id;
  final String name;
  final String city;
  final String area;
  final String address;
  final PitchFormat format;
  final String surface;
  final int price;
  final int peakPrice;
  final int weekendPrice;
  final int peakFrom;
  /// Explicit peak hours (`0..23`) configured by the owner and stored in
  /// `public.pitch_pricing_rules`. Empty falls back to `hour >= peakFrom`.
  final List<int> peakHours;
  final double rating;
  final int reviewCount;
  final double distance;
  final List<String> images;
  final List<String> facilities;
  final String open;
  final String close;
  final String description;
  final PitchStatus status;
  final String tenantId;
  final double x;
  final double y;
  final double? lat;
  final double? lng;
  final int? submittedAt;

  static const Map<String, (double lat, double lng)> _cityCenters = {
    'Casablanca': (33.5731, -7.5898),
    'Rabat': (34.0209, -6.8416),
    'Marrakech': (31.6295, -7.9811),
    'Tangier': (35.7595, -5.8340),
    'Tanger': (35.7595, -5.8340),
    'Tetouan': (35.5889, -5.3626),
    'Fes': (34.0181, -5.0078),
    'Agadir': (30.4278, -9.5981),
    'Meknes': (33.8935, -5.5547),
    'Oujda': (34.6814, -1.9086),
    'Kenitra': (34.2610, -6.5802),
  };

  /// True when the pitch operates 24 hours a day (`00:00` to `00:00` / `24:00`).
  bool get is24Hours =>
      open == '00:00' && (close == '00:00' || close == '24:00');

  /// Effective set of peak hours (`0..23`) within this pitch's schedule.
  List<int> get effectivePeakHours {
    if (peakHours.isNotEmpty) {
      return [...peakHours]..sort();
    }
    if (peakFrom >= 24) return const [];
    return [for (int h = peakFrom.clamp(0, 23); h < 24; h++) h];
  }

  /// Authoritative latitude from Supabase `pitches.latitude` when available,
  /// otherwise derived smoothly from the pitch's city center + relative offset.
  double get resolvedLat {
    if (lat != null && lat! >= -90 && lat! <= 90 && lat != 0) return lat!;
    final base = _cityCenters[city] ?? (33.5731, -7.5898);
    return base.$1 + ((50.0 - y) * 0.0012);
  }

  /// Authoritative longitude from Supabase `pitches.longitude` when available,
  /// otherwise derived smoothly from the pitch's city center + relative offset.
  double get resolvedLng {
    if (lng != null && lng! >= -180 && lng! <= 180 && lng != 0) return lng!;
    final base = _cityCenters[city] ?? (33.5731, -7.5898);
    return base.$2 + ((x - 50.0) * 0.0015);
  }

  const Pitch({
    required this.id,
    required this.name,
    required this.city,
    required this.area,
    required this.address,
    required this.format,
    required this.surface,
    required this.price,
    required this.peakPrice,
    required this.weekendPrice,
    required this.peakFrom,
    this.peakHours = const [],
    required this.rating,
    required this.reviewCount,
    required this.distance,
    required this.images,
    required this.facilities,
    required this.open,
    required this.close,
    required this.description,
    required this.status,
    required this.tenantId,
    required this.x,
    required this.y,
    this.lat,
    this.lng,
    this.submittedAt,
  });

  Pitch copyWith({
    String? id,
    String? name,
    String? city,
    String? area,
    String? address,
    PitchFormat? format,
    String? surface,
    int? price,
    int? peakPrice,
    int? weekendPrice,
    int? peakFrom,
    List<int>? peakHours,
    double? rating,
    int? reviewCount,
    double? distance,
    List<String>? images,
    List<String>? facilities,
    String? open,
    String? close,
    String? description,
    PitchStatus? status,
    String? tenantId,
    double? x,
    double? y,
    double? lat,
    double? lng,
    int? submittedAt,
  }) {
    return Pitch(
      id: id ?? this.id,
      name: name ?? this.name,
      city: city ?? this.city,
      area: area ?? this.area,
      address: address ?? this.address,
      format: format ?? this.format,
      surface: surface ?? this.surface,
      price: price ?? this.price,
      peakPrice: peakPrice ?? this.peakPrice,
      weekendPrice: weekendPrice ?? this.weekendPrice,
      peakFrom: peakFrom ?? this.peakFrom,
      peakHours: peakHours ?? this.peakHours,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      distance: distance ?? this.distance,
      images: images ?? this.images,
      facilities: facilities ?? this.facilities,
      open: open ?? this.open,
      close: close ?? this.close,
      description: description ?? this.description,
      status: status ?? this.status,
      tenantId: tenantId ?? this.tenantId,
      x: x ?? this.x,
      y: y ?? this.y,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      submittedAt: submittedAt ?? this.submittedAt,
    );
  }
}

class BookingCustomer {
  final String name;
  final String email;
  final String id;

  const BookingCustomer({
    required this.name,
    this.email = '',
    required this.id,
  });
}

class TimelineEntry {
  final String label;
  final int at;

  const TimelineEntry({required this.label, required this.at});
}

class Booking {
  final String id;
  final String code;
  final String pitchId;
  final String date;
  final String time;
  final int duration;
  final int price;
  final BookingCustomer customer;
  final BookingStatus status;
  final BookingSource source;
  final bool paymentCollected;
  final bool reviewed;
  final VerificationMethod? verificationMethod;
  final List<TimelineEntry> timeline;
  final int createdAt;

  const Booking({
    required this.id,
    required this.code,
    required this.pitchId,
    required this.date,
    required this.time,
    required this.duration,
    required this.price,
    required this.customer,
    required this.status,
    required this.source,
    required this.paymentCollected,
    this.reviewed = false,
    this.verificationMethod,
    required this.timeline,
    required this.createdAt,
  });

  Booking copyWith({
    BookingStatus? status,
    bool? paymentCollected,
    bool? reviewed,
    VerificationMethod? verificationMethod,
    List<TimelineEntry>? timeline,
  }) {
    return Booking(
      id: id,
      code: code,
      pitchId: pitchId,
      date: date,
      time: time,
      duration: duration,
      price: price,
      customer: customer,
      status: status ?? this.status,
      source: source,
      paymentCollected: paymentCollected ?? this.paymentCollected,
      reviewed: reviewed ?? this.reviewed,
      verificationMethod: verificationMethod ?? this.verificationMethod,
      timeline: timeline ?? this.timeline,
      createdAt: createdAt,
    );
  }
}

class Review {
  final String id;
  final String pitchId;
  final String author;
  final int rating;
  final String text;
  final int at;
  final Map<String, int>? scores;
  final String? reply;
  final bool flagged;

  const Review({
    required this.id,
    required this.pitchId,
    required this.author,
    required this.rating,
    required this.text,
    required this.at,
    this.scores,
    this.reply,
    this.flagged = false,
  });

  Review copyWith({
    String? reply,
    bool? flagged,
  }) {
    return Review(
      id: id,
      pitchId: pitchId,
      author: author,
      rating: rating,
      text: text,
      at: at,
      scores: scores,
      reply: reply ?? this.reply,
      flagged: flagged ?? this.flagged,
    );
  }
}

class Notice {
  final String id;
  final NoticeAudience audience;
  final NoticeType type;
  final String title;
  final String body;
  final int at;
  final bool read;
  final String? bookingId;

  const Notice({
    required this.id,
    required this.audience,
    required this.type,
    required this.title,
    required this.body,
    required this.at,
    required this.read,
    this.bookingId,
  });

  Notice copyWith({bool? read}) {
    return Notice(
      id: id,
      audience: audience,
      type: type,
      title: title,
      body: body,
      at: at,
      read: read ?? this.read,
      bookingId: bookingId,
    );
  }
}

/// Canonical default permissions for the three predefined Staff roles.
/// Owner-only capabilities (subscription/billing, ownership transfer, staff admin)
/// are NEVER included in Staff defaults or toggles.
Map<PermKey, bool> defaultPermissionsForStaffRole(StaffRole role) =>
    switch (role) {
      StaffRole.manager => const {
          PermKey.bookings: true,
          PermKey.requests: true,
          PermKey.walkins: true,
          PermKey.checkin: true,
          PermKey.revenue: true,
          PermKey.settings: false,
        },
      StaffRole.receptionist => const {
          PermKey.bookings: true,
          PermKey.requests: true,
          PermKey.walkins: true,
          PermKey.checkin: true,
          PermKey.revenue: false,
          PermKey.settings: false,
        },
      StaffRole.groundskeeper => const {
          PermKey.bookings: true,
          PermKey.requests: false,
          PermKey.walkins: false,
          PermKey.checkin: false,
          PermKey.revenue: false,
          PermKey.settings: false,
        },
    };

class StaffMember {
  final String id;
  final String? userId;
  final String name;
  final String email;
  final String? avatarUrl;
  final StaffRole role;
  final StaffStatus status;
  final Map<PermKey, bool> permissions;
  final bool isOwner;
  final Map<PermKey, bool> customOverrides;

  const StaffMember({
    required this.id,
    this.userId,
    required this.name,
    required this.email,
    this.avatarUrl,
    required this.role,
    required this.status,
    required this.permissions,
    this.isOwner = false,
    this.customOverrides = const {},
  });

  StaffMember copyWith({
    String? userId,
    String? name,
    String? email,
    String? avatarUrl,
    StaffRole? role,
    StaffStatus? status,
    Map<PermKey, bool>? permissions,
    bool? isOwner,
    Map<PermKey, bool>? customOverrides,
  }) {
    return StaffMember(
      id: id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      role: role ?? this.role,
      status: status ?? this.status,
      permissions: permissions ?? this.permissions,
      isOwner: isOwner ?? this.isOwner,
      customOverrides: customOverrides ?? this.customOverrides,
    );
  }
}

class PendingTenantInvitation {
  final String id;
  final String email;
  final StaffRole role;
  final String status;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final String? inviteUrl;
  final String? rawToken;

  const PendingTenantInvitation({
    required this.id,
    required this.email,
    required this.role,
    this.status = 'pending',
    this.expiresAt,
    this.createdAt,
    this.inviteUrl,
    this.rawToken,
  });
}

class InvitationPreview {
  final String? invitationId;
  final String? tenantId;
  final String tenantName;
  final StaffRole role;
  final String status; // valid | expired | revoked | accepted | invalid
  final DateTime? expiresAt;
  final String invitedEmailMasked;
  final bool emailMatchesCurrentUser;
  final List<String> defaultPermissions;

  const InvitationPreview({
    this.invitationId,
    this.tenantId,
    required this.tenantName,
    required this.role,
    required this.status,
    this.expiresAt,
    required this.invitedEmailMasked,
    required this.emailMatchesCurrentUser,
    required this.defaultPermissions,
  });

  bool get isValid => status == 'valid';
}

enum CallDelegationMode {
  ownerOnly('owner_only'),
  ownerAndStaff('owner_and_staff');

  const CallDelegationMode(this.dbValue);
  final String dbValue;

  static CallDelegationMode fromDb(String? v) =>
      v == 'owner_and_staff' ? ownerAndStaff : ownerOnly;
}

class TenantCallSettings {
  final String tenantId;
  final CallDelegationMode mode;
  final List<String> authorizedMemberIds;

  const TenantCallSettings({
    this.tenantId = '',
    this.mode = CallDelegationMode.ownerOnly,
    this.authorizedMemberIds = const [],
  });

  bool isMemberAuthorized(String memberId) =>
      mode == CallDelegationMode.ownerAndStaff &&
      authorizedMemberIds.contains(memberId);

  TenantCallSettings copyWith({
    String? tenantId,
    CallDelegationMode? mode,
    List<String>? authorizedMemberIds,
  }) {
    return TenantCallSettings(
      tenantId: tenantId ?? this.tenantId,
      mode: mode ?? this.mode,
      authorizedMemberIds: authorizedMemberIds ?? this.authorizedMemberIds,
    );
  }
}

enum BookingCallStatus {
  ringing('ringing'),
  accepted('accepted'),
  rejected('rejected'),
  ended('ended'),
  missed('missed'),
  cancelledByBooking('cancelled_by_booking');

  const BookingCallStatus(this.dbValue);
  final String dbValue;

  bool get isTerminal =>
      this == rejected ||
      this == ended ||
      this == missed ||
      this == cancelledByBooking;

  static BookingCallStatus fromDb(String? v) => switch (v) {
        'accepted' => accepted,
        'rejected' => rejected,
        'ended' => ended,
        'missed' => missed,
        'cancelled_by_booking' => cancelledByBooking,
        _ => ringing,
      };
}

class BookingCallSession {
  final String id;
  final String bookingId;
  final String tenantId;
  final String callerId;
  final String calleeId;
  final String callerRole; // 'player' | 'owner' | 'staff'
  final String peerName;
  final String pitchName;
  final String bookingLabel;
  final BookingCallStatus status;
  final bool isIncoming;
  final bool muted;
  final DateTime startedAt;
  final DateTime? answeredAt;
  final String? connectionState;

  const BookingCallSession({
    required this.id,
    required this.bookingId,
    required this.tenantId,
    required this.callerId,
    required this.calleeId,
    required this.callerRole,
    required this.peerName,
    required this.pitchName,
    required this.bookingLabel,
    required this.status,
    this.isIncoming = false,
    this.muted = false,
    required this.startedAt,
    this.answeredAt,
    this.connectionState,
  });

  BookingCallSession copyWith({
    BookingCallStatus? status,
    bool? muted,
    DateTime? answeredAt,
    String? connectionState,
  }) {
    return BookingCallSession(
      id: id,
      bookingId: bookingId,
      tenantId: tenantId,
      callerId: callerId,
      calleeId: calleeId,
      callerRole: callerRole,
      peerName: peerName,
      pitchName: pitchName,
      bookingLabel: bookingLabel,
      status: status ?? this.status,
      isIncoming: isIncoming,
      muted: muted ?? this.muted,
      startedAt: startedAt,
      answeredAt: answeredAt ?? this.answeredAt,
      connectionState: connectionState ?? this.connectionState,
    );
  }
}

class Tenant {
  final String id;
  final String name;
  final String owner;
  final String email;
  final String city;
  final PlanId plan;
  final int pitches;
  final int bookings;
  final String registered;
  final TenantStatus status;

  const Tenant({
    required this.id,
    required this.name,
    required this.owner,
    required this.email,
    required this.city,
    required this.plan,
    required this.pitches,
    required this.bookings,
    required this.registered,
    required this.status,
  });

  Tenant copyWith({
    String? name,
    PlanId? plan,
    TenantStatus? status,
  }) {
    return Tenant(
      id: id,
      name: name ?? this.name,
      owner: owner,
      email: email,
      city: city,
      plan: plan ?? this.plan,
      pitches: pitches,
      bookings: bookings,
      registered: registered,
      status: status ?? this.status,
    );
  }
}

class PlanInfo {
  final PlanId id;
  final String name;
  final int monthly;
  final String tagline;
  final int pitches;
  final int staff;
  final int maxTenants;
  final List<String> features;

  const PlanInfo({
    required this.id,
    required this.name,
    required this.monthly,
    required this.tagline,
    required this.pitches,
    required this.staff,
    this.maxTenants = 1,
    required this.features,
  });
}

class DayHours {
  final bool on;
  final String open;
  final String close;

  const DayHours({
    required this.on,
    required this.open,
    required this.close,
  });

  DayHours copyWith({bool? on, String? open, String? close}) => DayHours(
        on: on ?? this.on,
        open: open ?? this.open,
        close: close ?? this.close,
      );
}

class Closure {
  final String id;
  final String date;
  final String label;

  const Closure({
    required this.id,
    required this.date,
    required this.label,
  });
}

class BlockSlot {
  final String pitchId;
  final String date;
  final String time;
  final String reason;

  const BlockSlot({
    required this.pitchId,
    required this.date,
    required this.time,
    required this.reason,
  });
}

class ActivityEvent {
  final String id;
  final String role; // 'player' | 'owner' | 'staff' | 'admin' | 'system'
  final String text;
  final int at;

  const ActivityEvent({
    required this.id,
    required this.role,
    required this.text,
    required this.at,
  });
}

class ToastMessage {
  final int id;
  final String text;
  final ToastTone tone;

  const ToastMessage({
    required this.id,
    required this.text,
    required this.tone,
  });
}

class NavRequest {
  final Role role;
  final String target;
  final int n;

  const NavRequest({
    required this.role,
    required this.target,
    required this.n,
  });
}

class PlayerProfile {
  final String id;
  final String? clerkUserId;
  final String? username;
  final String? avatarUrl;
  final String name;
  final String email;
  final bool emailVerified;
  final String city;
  final String position;
  final String? bio;
  final String? preferredFormat;
  final String visibility;
  final String locale;

  const PlayerProfile({
    required this.id,
    this.clerkUserId,
    this.username,
    this.avatarUrl,
    required this.name,
    required this.email,
    this.emailVerified = true,
    required this.city,
    required this.position,
    this.bio,
    this.preferredFormat,
    this.visibility = 'public',
    this.locale = 'en',
  });

  bool get canAccessApp => emailVerified;

  PlayerProfile copyWith({
    String? clerkUserId,
    String? username,
    String? avatarUrl,
    String? name,
    String? email,
    bool? emailVerified,
    String? city,
    String? position,
    String? bio,
    String? preferredFormat,
    String? visibility,
    String? locale,
  }) {
    return PlayerProfile(
      id: id,
      clerkUserId: clerkUserId ?? this.clerkUserId,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      name: name ?? this.name,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      city: city ?? this.city,
      position: position ?? this.position,
      bio: bio ?? this.bio,
      preferredFormat: preferredFormat ?? this.preferredFormat,
      visibility: visibility ?? this.visibility,
      locale: locale ?? this.locale,
    );
  }
}

class BusinessSettingsData {
  final String name;
  final String email;
  final String city;
  final String address;
  final bool autoAccept;
  final String policy;

  const BusinessSettingsData({
    required this.name,
    required this.email,
    required this.city,
    required this.address,
    required this.autoAccept,
    required this.policy,
  });

  BusinessSettingsData copyWith({
    String? name,
    String? email,
    String? city,
    String? address,
    bool? autoAccept,
    String? policy,
  }) {
    return BusinessSettingsData(
      name: name ?? this.name,
      email: email ?? this.email,
      city: city ?? this.city,
      address: address ?? this.address,
      autoAccept: autoAccept ?? this.autoAccept,
      policy: policy ?? this.policy,
    );
  }
}

class PlanSelection {
  final PlanId id;
  final BillingCycle billing;

  const PlanSelection({required this.id, required this.billing});
}

class AppFlags {
  final bool playerAuthed;
  final bool playerProfileCompleted;
  final bool ownerOnboarded;
  final bool staffAuthed;
  final bool adminAuthed;

  const AppFlags({
    this.playerAuthed = false,
    this.playerProfileCompleted = true,
    this.ownerOnboarded = false,
    this.staffAuthed = false,
    this.adminAuthed = false,
  });

  AppFlags copyWith({
    bool? playerAuthed,
    bool? playerProfileCompleted,
    bool? ownerOnboarded,
    bool? staffAuthed,
    bool? adminAuthed,
  }) {
    return AppFlags(
      playerAuthed: playerAuthed ?? this.playerAuthed,
      playerProfileCompleted:
          playerProfileCompleted ?? this.playerProfileCompleted,
      ownerOnboarded: ownerOnboarded ?? this.ownerOnboarded,
      staffAuthed: staffAuthed ?? this.staffAuthed,
      adminAuthed: adminAuthed ?? this.adminAuthed,
    );
  }
}

class PlayerAppSettings {
  final String language;
  final bool bookingUpdates;
  final bool reminders;
  final bool promos;
  final bool publicProfile;
  final bool location;

  const PlayerAppSettings({
    this.language = 'English',
    this.bookingUpdates = true,
    this.reminders = true,
    this.promos = false,
    this.publicProfile = true,
    this.location = true,
  });

  PlayerAppSettings copyWith({
    String? language,
    bool? bookingUpdates,
    bool? reminders,
    bool? promos,
    bool? publicProfile,
    bool? location,
  }) {
    return PlayerAppSettings(
      language: language ?? this.language,
      bookingUpdates: bookingUpdates ?? this.bookingUpdates,
      reminders: reminders ?? this.reminders,
      promos: promos ?? this.promos,
      publicProfile: publicProfile ?? this.publicProfile,
      location: location ?? this.location,
    );
  }
}

class ExtraCustomer {
  final String name;
  final String email;
  final int visits;
  final String last;

  const ExtraCustomer({
    required this.name,
    required this.email,
    required this.visits,
    required this.last,
  });
}

class DayHoursResult {
  final int open;
  final int close;
  final bool closed;
  final String reason;

  const DayHoursResult({
    required this.open,
    required this.close,
    required this.closed,
    required this.reason,
  });
}

class BookingVerificationPass {
  final String credentialId;
  final String bookingId;
  final String tenantId;
  final String qrToken;
  final String pin;
  final int expiresAt;
  final int? usedAt;
  final int? revokedAt;
  final int failedAttempts;
  final int? lockedUntil;
  final int rotationCount;

  const BookingVerificationPass({
    required this.credentialId,
    required this.bookingId,
    required this.tenantId,
    required this.qrToken,
    required this.pin,
    required this.expiresAt,
    this.usedAt,
    this.revokedAt,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.rotationCount = 0,
  });

  bool isLocked(int nowMs) => lockedUntil != null && lockedUntil! > nowMs;
  bool get isActive => usedAt == null && revokedAt == null;

  BookingVerificationPass copyWith({
    String? credentialId,
    String? qrToken,
    String? pin,
    int? expiresAt,
    int? usedAt,
    int? revokedAt,
    int? failedAttempts,
    int? lockedUntil,
    bool clearLock = false,
    int? rotationCount,
  }) {
    return BookingVerificationPass(
      credentialId: credentialId ?? this.credentialId,
      bookingId: bookingId,
      tenantId: tenantId,
      qrToken: qrToken ?? this.qrToken,
      pin: pin ?? this.pin,
      expiresAt: expiresAt ?? this.expiresAt,
      usedAt: usedAt ?? this.usedAt,
      revokedAt: revokedAt ?? this.revokedAt,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: clearLock ? null : (lockedUntil ?? this.lockedUntil),
      rotationCount: rotationCount ?? this.rotationCount,
    );
  }
}

class QrPinVerifyOutcome {
  final bool isVerified;
  final VerificationAttemptResult result;
  final String message;
  final int? attemptsLeft;
  final int? lockedUntil;
  final Booking? booking;
  final Pitch? pitch;

  const QrPinVerifyOutcome({
    required this.isVerified,
    required this.result,
    required this.message,
    this.attemptsLeft,
    this.lockedUntil,
    this.booking,
    this.pitch,
  });
}

class AttendanceDispute {
  final String id;
  final String code;
  final String tenantId;
  final String bookingId;
  final String playerId;
  final String playerName;
  final String reason;
  final DisputeStatus status;
  final String? reviewedBy;
  final int? reviewedAt;
  final String? resolutionNote;
  final int createdAt;

  const AttendanceDispute({
    required this.id,
    required this.code,
    required this.tenantId,
    required this.bookingId,
    required this.playerId,
    required this.playerName,
    required this.reason,
    required this.status,
    this.reviewedBy,
    this.reviewedAt,
    this.resolutionNote,
    required this.createdAt,
  });

  AttendanceDispute copyWith({
    DisputeStatus? status,
    String? reviewedBy,
    int? reviewedAt,
    String? resolutionNote,
  }) {
    return AttendanceDispute(
      id: id,
      code: code,
      tenantId: tenantId,
      bookingId: bookingId,
      playerId: playerId,
      playerName: playerName,
      reason: reason,
      status: status ?? this.status,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      resolutionNote: resolutionNote ?? this.resolutionNote,
      createdAt: createdAt,
    );
  }
}

class PlayerReliability {
  final String playerId;
  final String playerName;
  final int completedGames;
  final int eligibleNoShows;
  final int openDisputedNoShows;
  final int excusedNoShows;
  final int playerCancelledBookings;
  final int eligibleSampleSize;
  final bool hasMinimumSample;
  final double? attendanceRate;

  const PlayerReliability({
    required this.playerId,
    required this.playerName,
    required this.completedGames,
    required this.eligibleNoShows,
    required this.openDisputedNoShows,
    required this.excusedNoShows,
    required this.playerCancelledBookings,
    required this.eligibleSampleSize,
    required this.hasMinimumSample,
    required this.attendanceRate,
  });

  String get tierLabel {
    if (!hasMinimumSample) return 'Building sample';
    final r = attendanceRate ?? 100;
    if (r >= 95) return 'Exemplary';
    if (r >= 85) return 'Reliable';
    if (r >= 70) return 'Fair';
    return 'Needs attention';
  }
}
