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
  noShow('no-show');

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
  final String phone;
  final int? submittedAt;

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
    required this.phone,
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
    String? phone,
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
      phone: phone ?? this.phone,
      submittedAt: submittedAt ?? this.submittedAt,
    );
  }
}

class BookingCustomer {
  final String name;
  final String phone;
  final String id;

  const BookingCustomer({
    required this.name,
    required this.phone,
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

class StaffMember {
  final String id;
  final String name;
  final String phone;
  final StaffRole role;
  final StaffStatus status;
  final Map<PermKey, bool> permissions;

  const StaffMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.status,
    required this.permissions,
  });

  StaffMember copyWith({
    String? name,
    String? phone,
    StaffRole? role,
    StaffStatus? status,
    Map<PermKey, bool>? permissions,
  }) {
    return StaffMember(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      status: status ?? this.status,
      permissions: permissions ?? this.permissions,
    );
  }
}

class Tenant {
  final String id;
  final String name;
  final String owner;
  final String email;
  final String phone;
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
    required this.phone,
    required this.city,
    required this.plan,
    required this.pitches,
    required this.bookings,
    required this.registered,
    required this.status,
  });

  Tenant copyWith({
    PlanId? plan,
    TenantStatus? status,
  }) {
    return Tenant(
      id: id,
      name: name,
      owner: owner,
      email: email,
      phone: phone,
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
  final List<String> features;

  const PlanInfo({
    required this.id,
    required this.name,
    required this.monthly,
    required this.tagline,
    required this.pitches,
    required this.staff,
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
  final String phone;
  final String email;
  final bool emailVerified;
  final bool phoneVerified;
  final String city;
  final String position;

  const PlayerProfile({
    required this.id,
    this.clerkUserId,
    this.username,
    this.avatarUrl,
    required this.name,
    required this.phone,
    required this.email,
    this.emailVerified = true,
    this.phoneVerified = true,
    required this.city,
    required this.position,
  });

  bool get canAccessApp => emailVerified || phoneVerified;

  PlayerProfile copyWith({
    String? clerkUserId,
    String? username,
    String? avatarUrl,
    String? name,
    String? phone,
    String? email,
    bool? emailVerified,
    bool? phoneVerified,
    String? city,
    String? position,
  }) {
    return PlayerProfile(
      id: id,
      clerkUserId: clerkUserId ?? this.clerkUserId,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      city: city ?? this.city,
      position: position ?? this.position,
    );
  }
}

class BusinessSettingsData {
  final String name;
  final String phone;
  final String city;
  final String address;
  final bool autoAccept;
  final String policy;

  const BusinessSettingsData({
    required this.name,
    required this.phone,
    required this.city,
    required this.address,
    required this.autoAccept,
    required this.policy,
  });

  BusinessSettingsData copyWith({
    String? name,
    String? phone,
    String? city,
    String? address,
    bool? autoAccept,
    String? policy,
  }) {
    return BusinessSettingsData(
      name: name ?? this.name,
      phone: phone ?? this.phone,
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
  final bool ownerOnboarded;
  final bool staffAuthed;
  final bool adminAuthed;

  const AppFlags({
    this.playerAuthed = false,
    this.ownerOnboarded = false,
    this.staffAuthed = false,
    this.adminAuthed = false,
  });

  AppFlags copyWith({
    bool? playerAuthed,
    bool? ownerOnboarded,
    bool? staffAuthed,
    bool? adminAuthed,
  }) {
    return AppFlags(
      playerAuthed: playerAuthed ?? this.playerAuthed,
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
  final String phone;
  final int visits;
  final String last;

  const ExtraCustomer({
    required this.name,
    required this.phone,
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
