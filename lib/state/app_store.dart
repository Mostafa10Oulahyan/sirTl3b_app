import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../core/env/env.dart';
import '../core/utils/format.dart';
import '../data/models.dart';
import '../data/seed.dart';

const String ownerTenantId = 't1';
final Set<int> handledNav = <int>{};

const List<BookingStatus> _activeStatuses = [
  BookingStatus.pending,
  BookingStatus.confirmed,
  BookingStatus.checkedIn,
  BookingStatus.completed,
  BookingStatus.noShow,
];

class AppStore extends ChangeNotifier {
  AppStore() {
    final t0 = DateTime.now().millisecondsSinceEpoch;
    _pitches = buildSeedPitches(t0);
    _bookings = buildSeedBookings(t0);
    _reviews = buildSeedReviews(t0);
    _notices = buildSeedNotices(t0);
    _staff = buildSeedStaff();
    _tenants = List<Tenant>.from(seedTenants);
    _disputes = buildSeedDisputes(t0);
    _passes = _buildInitialPasses(_bookings, t0);
    _blocks = [
      BlockSlot(
        pitchId: 'p1',
        date: dayKey(0),
        time: '23:00',
        reason: 'Turf maintenance',
      ),
    ];
    _activity = [
      ActivityEvent(
        id: 'a1',
        role: 'player',
        text: 'Hamza Naciri requested Atlas Football · today 21:00',
        at: t0 - 14 * 60000,
      ),
      ActivityEvent(
        id: 'a2',
        role: 'staff',
        text: 'Reda checked in Mehdi Lahlou · Atlas Football 19:00',
        at: t0 - 40 * 60000,
      ),
      ActivityEvent(
        id: 'a3',
        role: 'owner',
        text: 'Atlas Sports Group registered walk-in FC Maarif',
        at: t0 - 2 * 3600000,
      ),
    ];
    _hours = List<DayHours>.generate(
      weekdays.length,
      (i) => DayHours(
        on: true,
        open: i >= 5 ? '08:00' : '09:00',
        close: '00:00',
      ),
    );
    _closures = [
      Closure(id: 'c1', date: dayKey(9), label: 'Eid al-Adha'),
      Closure(id: 'c2', date: dayKey(10), label: 'Eid al-Adha'),
    ];
  }

  int _uid = 100;
  int _toastCounter = 0;
  final Random _rng = Random();

  String newId(String prefix) => '$prefix${++_uid}';

  Role _role = Role.player;
  String _activeTenantId = ownerTenantId;
  late List<Pitch> _pitches;
  late List<Booking> _bookings;
  late List<Review> _reviews;
  late List<Notice> _notices;
  late List<StaffMember> _staff;
  late List<Tenant> _tenants;
  late List<AttendanceDispute> _disputes;
  late Map<String, BookingVerificationPass> _passes;
  List<String> _favorites = ['p1', 'p4'];
  late List<BlockSlot> _blocks;
  late List<ActivityEvent> _activity;
  PlayerProfile _profile = seedMe;
  BusinessSettingsData _business = const BusinessSettingsData(
    name: 'Atlas Sports Group',
    phone: '+212 5 22 39 14 20',
    city: 'Casablanca',
    address: 'Bd de la Corniche, Ain Diab',
    autoAccept: false,
    policy: '6h',
  );
  PlanSelection _plan = const PlanSelection(
    id: PlanId.pro,
    billing: BillingCycle.monthly,
  );
  AppFlags _flags = const AppFlags();
  List<ToastMessage> _toasts = const [];
  NavRequest? _navRequest;
  PlayerAppSettings _settings = const PlayerAppSettings();
  late List<DayHours> _hours;
  late List<Closure> _closures;

  Role get role => _role;
  String get activeTenantId => _activeTenantId;
  Tenant get activeTenant =>
      _tenants.firstWhere((t) => t.id == _activeTenantId, orElse: () => _tenants.first);
  List<Tenant> get ownerWorkspaces =>
      _tenants.where((t) => t.id == 't1' || t.id == 't2').toList();
  List<Pitch> get pitches => _pitches;
  List<Booking> get bookings => _bookings;
  List<Review> get reviews => _reviews;
  List<Notice> get notices => _notices;
  List<StaffMember> get staff => _staff;
  List<Tenant> get tenants => _tenants;
  List<AttendanceDispute> get disputes => _disputes;
  List<AttendanceDispute> get venueDisputes =>
      _disputes.where((d) => d.tenantId == _activeTenantId).toList();
  List<String> get favorites => _favorites;
  List<BlockSlot> get blocks => _blocks;
  List<ActivityEvent> get activity => _activity;
  PlayerProfile get profile => _profile;
  BusinessSettingsData get business => _business;
  PlanSelection get plan => _plan;
  AppFlags get flags => _flags;
  List<ToastMessage> get toasts => _toasts;
  NavRequest? get navRequest => _navRequest;
  PlayerAppSettings get settings => _settings;
  List<DayHours> get hours => _hours;
  List<Closure> get closures => _closures;

  void resetAll() {
    final fresh = AppStore();
    _role = fresh._role;
    _activeTenantId = fresh._activeTenantId;
    _pitches = fresh._pitches;
    _bookings = fresh._bookings;
    _reviews = fresh._reviews;
    _notices = fresh._notices;
    _staff = fresh._staff;
    _tenants = fresh._tenants;
    _disputes = fresh._disputes;
    _passes = fresh._passes;
    _favorites = fresh._favorites;
    _blocks = fresh._blocks;
    _activity = fresh._activity;
    _profile = fresh._profile;
    _business = fresh._business;
    _plan = fresh._plan;
    _flags = fresh._flags;
    _toasts = const [];
    _navRequest = null;
    _settings = fresh._settings;
    _hours = fresh._hours;
    _closures = fresh._closures;
    handledNav.clear();
    notifyListeners();
  }

  void setRole(Role r) {
    _role = r;
    notifyListeners();
  }

  void go(Role r, String target) {
    _role = r;
    _navRequest = NavRequest(
      role: r,
      target: target,
      n: DateTime.now().microsecondsSinceEpoch,
    );
    notifyListeners();
  }

  void toast(String text, [ToastTone tone = ToastTone.success]) {
    final id = ++_toastCounter;
    _toasts = [..._toasts, ToastMessage(id: id, text: text, tone: tone)];
    notifyListeners();
    Timer(const Duration(milliseconds: 2800), () {
      _toasts = _toasts.where((x) => x.id != id).toList();
      notifyListeners();
    });
  }

  void _log(String r, String text) {
    _activity = [
      ActivityEvent(
        id: newId('a'),
        role: r,
        text: text,
        at: DateTime.now().millisecondsSinceEpoch,
      ),
      ..._activity,
    ].take(40).toList();
  }

  void _notify({
    required NoticeAudience audience,
    required NoticeType type,
    required String title,
    required String body,
    String? bookingId,
  }) {
    _notices = [
      Notice(
        id: newId('n'),
        audience: audience,
        type: type,
        title: title,
        body: body,
        at: DateTime.now().millisecondsSinceEpoch,
        read: false,
        bookingId: bookingId,
      ),
      ..._notices,
    ];
  }

  Pitch pitchById(String id) => _pitches.firstWhere((p) => p.id == id);

  Pitch? maybePitchById(String id) {
    for (final p in _pitches) {
      if (p.id == id) return p;
    }
    return null;
  }

  DayHoursResult dayHours(String pitchId, String date) {
    final p = pitchById(pitchId);
    var open = toMin(p.open);
    var close = toMin(p.close, isClose: true);
    if (p.tenantId == _activeTenantId) {
      for (final c in _closures) {
        if (c.date == date) {
          return DayHoursResult(
            open: open,
            close: close,
            closed: true,
            reason: c.label,
          );
        }
      }
      final d = _hours[weekdayIdx(date)];
      if (!d.on) {
        return DayHoursResult(
          open: open,
          close: close,
          closed: true,
          reason: 'Closed on ${fmtDate(date, weekdayOnly: true)}s',
        );
      }
      open = max(open, toMin(d.open));
      close = min(close, toMin(d.close, isClose: true));
    }
    return DayHoursResult(
      open: open,
      close: close,
      closed: close <= open,
      reason: close <= open ? 'No opening hours set' : '',
    );
  }

  List<String> slotsFor(String pitchId, String date) {
    final h = dayHours(pitchId, date);
    final out = <String>[];
    if (h.closed) return out;
    for (var m = ((h.open / 60).ceil()) * 60; m + 60 <= h.close; m += 60) {
      out.add(fromMin(m));
    }
    return out;
  }

  SlotState slotState(String pitchId, String date, String time,
      {String? ignoreId}) {
    for (final x in _bookings) {
      if (x.id != ignoreId &&
          x.pitchId == pitchId &&
          x.date == date &&
          x.time == time &&
          _activeStatuses.contains(x.status)) {
        return x.status == BookingStatus.pending
            ? SlotState.pending
            : SlotState.booked;
      }
    }
    if (!slotsFor(pitchId, date).contains(time)) return SlotState.closed;
    if (_blocks.any(
        (x) => x.pitchId == pitchId && x.date == date && x.time == time)) {
      return SlotState.blocked;
    }
    if (date == dayKey(0) && hourOf(time) <= DateTime.now().hour) {
      return SlotState.past;
    }
    return SlotState.available;
  }

  bool canBook(String pitchId, String date, String time, int duration) {
    final list = slotsFor(pitchId, date);
    final idx = list.indexOf(time);
    if (idx < 0) return false;
    final steps = (duration / 60).ceil();
    for (var i = 0; i < steps; i++) {
      if (idx + i >= list.length) return false;
      final t = list[idx + i];
      if (slotState(pitchId, date, t) != SlotState.available) return false;
    }
    return true;
  }

  int availableCount(String pitchId, [String? date]) {
    final d = date ?? dayKey(0);
    return slotsFor(pitchId, d)
        .where((t) => slotState(pitchId, d, t) == SlotState.available)
        .length;
  }

  Booking createBooking({
    required String pitchId,
    required String date,
    required String time,
    required int duration,
    required int price,
    required String name,
    required String phone,
  }) {
    final p = pitchById(pitchId);
    final autoConfirm = p.tenantId == _activeTenantId && _business.autoAccept;
    final now = DateTime.now().millisecondsSinceEpoch;
    final b = Booking(
      id: newId('b'),
      code: bookingCode(),
      pitchId: pitchId,
      date: date,
      time: time,
      duration: duration,
      price: price,
      customer: BookingCustomer(name: name, phone: phone, id: seedMe.id),
      status: autoConfirm ? BookingStatus.confirmed : BookingStatus.pending,
      source: BookingSource.app,
      paymentCollected: false,
      timeline: [
        TimelineEntry(label: 'Booking requested', at: now),
        if (autoConfirm)
          TimelineEntry(label: 'Auto-confirmed by venue', at: now),
      ],
      createdAt: now,
    );
    _bookings = [b, ..._bookings];
    if (autoConfirm) {
      _issuePassInternal(b, now);
    }
    _notify(
      audience: NoticeAudience.owner,
      type: NoticeType.request,
      title: 'New booking request',
      body: '$name requested ${p.name} · ${relDay(date)} at $time.',
      bookingId: b.id,
    );
    _notify(
      audience: NoticeAudience.staff,
      type: NoticeType.request,
      title: 'New booking request',
      body: '$name · ${p.name} · ${relDay(date)} $time',
      bookingId: b.id,
    );
    _log('player', '$name requested ${p.name} · ${relDay(date)} $time');
    notifyListeners();
    return b;
  }

  static const Map<BookingStatus, String> _statusCopy = {
    BookingStatus.confirmed: 'Confirmed by venue',
    BookingStatus.rejected: 'Declined by venue',
    BookingStatus.checkedIn: 'Checked in at venue',
    BookingStatus.completed: 'Match completed · Paid at venue',
    BookingStatus.noShow: 'Marked as no-show',
    BookingStatus.cancelled: 'Cancelled',
  };

  void setStatus(String id, BookingStatus status, [Role actor = Role.owner]) {
    Booking? target;
    for (final x in _bookings) {
      if (x.id == id) {
        target = x;
        break;
      }
    }
    if (target == null) return;
    final b = target;
    final p = pitchById(b.pitchId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final label = (actor == Role.player && status == BookingStatus.cancelled)
        ? 'Cancelled by player'
        : (status == BookingStatus.checkedIn
            ? 'Checked in manually by staff'
            : (_statusCopy[status] ?? status.key));

    Booking? updatedBooking;
    _bookings = _bookings
        .map((x) {
          if (x.id != id) return x;
          updatedBooking = x.copyWith(
            status: status,
            paymentCollected: status == BookingStatus.completed ||
                    status == BookingStatus.checkedIn
                ? true
                : x.paymentCollected,
            verificationMethod: (status == BookingStatus.checkedIn ||
                    status == BookingStatus.noShow)
                ? VerificationMethod.manualOverride
                : x.verificationMethod,
            timeline: [
              ...x.timeline,
              TimelineEntry(label: label, at: now),
            ],
          );
          return updatedBooking!;
        })
        .toList();

    if (status == BookingStatus.confirmed &&
        updatedBooking != null &&
        updatedBooking!.source == BookingSource.app) {
      _issuePassInternal(updatedBooking!, now);
    } else if (status == BookingStatus.cancelled ||
        status == BookingStatus.checkedIn ||
        status == BookingStatus.noShow) {
      final existing = _passes[id];
      if (existing != null && existing.isActive) {
        _passes = {
          ..._passes,
          id: existing.copyWith(revokedAt: now),
        };
      }
    }

    if (b.customer.id == seedMe.id) {
      if (status == BookingStatus.confirmed) {
        _notify(
          audience: NoticeAudience.player,
          type: NoticeType.confirmed,
          title: 'Booking confirmed · Arrival QR ready',
          body:
              '${p.name} confirmed your match · ${relDay(b.date)} at ${b.time}. Open your booking to view your QR & PIN pass.',
          bookingId: id,
        );
      }
      if (status == BookingStatus.checkedIn) {
        _notify(
          audience: NoticeAudience.player,
          type: NoticeType.checkin,
          title: 'Checked in at ${p.name}',
          body: 'Your arrival was recorded at the front desk. Enjoy your match!',
          bookingId: id,
        );
      }
      if (status == BookingStatus.noShow) {
        _notify(
          audience: NoticeAudience.player,
          type: NoticeType.dispute,
          title: 'Attendance marked as no-show',
          body:
              '${p.name} marked ${relDay(b.date)} ${b.time} as no-show. You can submit a dispute within ${Env.disputeWindowDays} days.',
          bookingId: id,
        );
      }
      if (status == BookingStatus.rejected) {
        _notify(
          audience: NoticeAudience.player,
          type: NoticeType.rejected,
          title: 'Booking declined',
          body:
              '${p.name} couldn’t accept ${relDay(b.date)} at ${b.time}. Try another slot.',
          bookingId: id,
        );
      }
      if (status == BookingStatus.completed) {
        _notify(
          audience: NoticeAudience.player,
          type: NoticeType.review,
          title: 'How was ${p.name}?',
          body: 'Your match is complete. Leave a review to earn XP.',
          bookingId: id,
        );
      }
    }
    if (status == BookingStatus.cancelled && actor == Role.player) {
      _notify(
        audience: NoticeAudience.owner,
        type: NoticeType.cancelled,
        title: 'Booking cancelled',
        body:
            '${b.customer.name} cancelled ${p.name} · ${relDay(b.date)} ${b.time}. Slot is open again.',
        bookingId: id,
      );
    }

    final who = actor == Role.player
        ? b.customer.name
        : actor == Role.staff
            ? 'Reda (staff)'
            : actor == Role.admin
                ? 'Admin'
                : _business.name;
    const verb = <BookingStatus, String>{
      BookingStatus.confirmed: 'accepted',
      BookingStatus.rejected: 'declined',
      BookingStatus.checkedIn: 'checked in',
      BookingStatus.completed: 'completed',
      BookingStatus.noShow: 'marked no-show for',
      BookingStatus.cancelled: 'cancelled',
    };
    final custPart = actor == Role.player ? '' : '${b.customer.name} · ';
    _log(
      actor.name,
      '$who ${verb[status] ?? status.key} $custPart${p.name} ${b.time}',
    );
    notifyListeners();
  }

  Booking addWalkIn({
    required String pitchId,
    required String date,
    required String time,
    required int duration,
    required int price,
    required String name,
    required String phone,
    required bool paid,
    required Role actor,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final b = Booking(
      id: newId('b'),
      code: bookingCode(),
      pitchId: pitchId,
      date: date,
      time: time,
      duration: duration,
      price: price,
      customer: BookingCustomer(
        name: name,
        phone: phone,
        id: name.toLowerCase().replaceAll(RegExp(r'\s+'), '-'),
      ),
      status: paid ? BookingStatus.checkedIn : BookingStatus.confirmed,
      source: BookingSource.walkIn,
      paymentCollected: paid,
      timeline: [
        TimelineEntry(label: 'Walk-in registered at desk', at: now),
        if (paid)
          TimelineEntry(label: 'Checked in · Cash collected', at: now),
      ],
      createdAt: now,
    );
    _bookings = [b, ..._bookings];
    _log(
      actor.name,
      '${actor == Role.staff ? 'Reda' : _business.name} registered walk-in $name · ${pitchById(pitchId).name} $time',
    );
    notifyListeners();
    return b;
  }

  void addReview({
    required String pitchId,
    String? bookingId,
    required int rating,
    required Map<String, int> scores,
    required String text,
  }) {
    final r = Review(
      id: newId('r'),
      pitchId: pitchId,
      author: _profile.name,
      rating: rating,
      text: text,
      at: DateTime.now().millisecondsSinceEpoch,
      scores: scores,
    );
    _reviews = [r, ..._reviews];
    _pitches = _pitches
        .map((p) => p.id == pitchId
            ? p.copyWith(
                rating:
                    (((p.rating * p.reviewCount + rating) / (p.reviewCount + 1)) *
                                10)
                            .round() /
                        10,
                reviewCount: p.reviewCount + 1,
              )
            : p)
        .toList();
    if (bookingId != null) {
      _bookings = _bookings
          .map((b) => b.id == bookingId ? b.copyWith(reviewed: true) : b)
          .toList();
    }
    final p = pitchById(pitchId);
    if (p.tenantId == _activeTenantId) {
      final snippet = text.length > 60 ? text.substring(0, 60) : text;
      _notify(
        audience: NoticeAudience.owner,
        type: NoticeType.review,
        title: 'New $rating-star review',
        body: '${_profile.name}: “$snippet”',
      );
    }
    _log('player', '${_profile.name} reviewed ${p.name} · $rating★');
    notifyListeners();
  }

  void setDayHours(List<int> days, {bool? on, String? open, String? close}) {
    _hours = [
      for (var i = 0; i < _hours.length; i++)
        if (days.contains(i))
          _hours[i].copyWith(on: on, open: open, close: close)
        else
          _hours[i],
    ];
    _log(
      'owner',
      '${_business.name} updated opening hours (${days.map((i) => weekdays[i]).join(', ')})',
    );
    notifyListeners();
  }

  void addClosure(String date, String label) {
    final list = [
      ..._closures.where((x) => x.date != date),
      Closure(id: newId('c'), date: date, label: label),
    ]..sort((a, b) => a.date.compareTo(b.date));
    _closures = list;
    _log('owner', '${_business.name} closed the venue on ${fmtDate(date)} · $label');
    notifyListeners();
  }

  void removeClosure(String id) {
    _closures = _closures.where((c) => c.id != id).toList();
    notifyListeners();
  }

  void setFlag({
    bool? playerAuthed,
    bool? ownerOnboarded,
    bool? staffAuthed,
    bool? adminAuthed,
  }) {
    _flags = _flags.copyWith(
      playerAuthed: playerAuthed,
      ownerOnboarded: ownerOnboarded,
      staffAuthed: staffAuthed,
      adminAuthed: adminAuthed,
    );
    notifyListeners();
  }

  void toggleFavorite(String id) {
    final on = !_favorites.contains(id);
    _favorites = on
        ? [..._favorites, id]
        : _favorites.where((x) => x != id).toList();
    toast(on ? 'Saved to favorites' : 'Removed from favorites', ToastTone.info);
  }

  void cancelBooking(String id) => setStatus(id, BookingStatus.cancelled, Role.player);

  void replyReview(String id, String reply) {
    _reviews = _reviews
        .map((r) => r.id == id ? r.copyWith(reply: reply) : r)
        .toList();
    notifyListeners();
  }

  void moderateReview(String id, bool remove) {
    _reviews = remove
        ? _reviews.where((r) => r.id != id).toList()
        : _reviews
            .map((r) => r.id == id ? r.copyWith(flagged: false) : r)
            .toList();
    notifyListeners();
  }

  void savePitch(Pitch p, bool isNew) {
    _pitches = isNew
        ? [..._pitches, p]
        : _pitches.map((x) => x.id == p.id ? p : x).toList();
    if (isNew) {
      _log('owner', '${_business.name} submitted ${p.name} for review');
    }
    notifyListeners();
  }

  void updatePitch(String id, Pitch Function(Pitch current) updater) {
    _pitches = _pitches.map((x) => x.id == id ? updater(x) : x).toList();
    notifyListeners();
  }

  void moderatePitch(String id, PitchStatus status) {
    final p = pitchById(id);
    _pitches = _pitches
        .map((x) => x.id == id ? x.copyWith(status: status) : x)
        .toList();
    if (p.tenantId == _activeTenantId) {
      final ok = status == PitchStatus.published;
      _notify(
        audience: NoticeAudience.owner,
        type: ok ? NoticeType.confirmed : NoticeType.rejected,
        title: ok ? 'Pitch approved & live' : 'Pitch needs changes',
        body: ok
            ? '${p.name} is now visible to players on the marketplace.'
            : 'Our team requested changes on ${p.name}.',
      );
    }
    _log(
      'admin',
      'Admin ${status == PitchStatus.published ? 'approved' : 'rejected'} ${p.name}',
    );
    notifyListeners();
  }

  void toggleBlock(String pitchId, String date, String time,
      [String reason = 'Blocked by owner']) {
    final exists = _blocks
        .any((b) => b.pitchId == pitchId && b.date == date && b.time == time);
    _blocks = exists
        ? _blocks
            .where((b) =>
                !(b.pitchId == pitchId && b.date == date && b.time == time))
            .toList()
        : [
            ..._blocks,
            BlockSlot(pitchId: pitchId, date: date, time: time, reason: reason),
          ];
    toast(
      exists ? 'Slot $time reopened' : 'Slot $time blocked',
      ToastTone.info,
    );
  }

  void markRead(NoticeAudience audience) {
    _notices = _notices
        .map((n) => n.audience == audience ? n.copyWith(read: true) : n)
        .toList();
    notifyListeners();
  }

  void saveStaff(StaffMember s) {
    final exists = _staff.any((x) => x.id == s.id);
    _staff = exists
        ? _staff.map((x) => x.id == s.id ? s : x).toList()
        : [..._staff, s];
    notifyListeners();
  }

  void setTenantStatus(String id, TenantStatus status) {
    String? name;
    _tenants = _tenants.map((t) {
      if (t.id == id) {
        name = t.name;
        return t.copyWith(status: status);
      }
      return t;
    }).toList();
    _log('admin', 'Admin set ${name ?? id} to ${status.name}');
    notifyListeners();
  }

  void setTenantPlan(String id, PlanId planId) {
    _tenants = _tenants
        .map((t) => t.id == id ? t.copyWith(plan: planId) : t)
        .toList();
    notifyListeners();
  }

  void setProfile(PlayerProfile p) {
    _profile = p;
    notifyListeners();
  }

  void setBusiness(BusinessSettingsData b) {
    _business = b;
    notifyListeners();
  }

  void setSettings(PlayerAppSettings s) {
    _settings = s;
    notifyListeners();
  }

  void setPlan(PlanId id, BillingCycle billing) {
    _plan = PlanSelection(id: id, billing: billing);
    _tenants = _tenants
        .map((t) => t.id == _activeTenantId ? t.copyWith(plan: id) : t)
        .toList();
    final title = id.key[0].toUpperCase() + id.key.substring(1);
    _log('owner', '${_business.name} switched to the $title plan (${billing.name})');
    notifyListeners();
  }

  void switchWorkspace(String tenantId) {
    final target = _tenants.where((t) => t.id == tenantId).firstOrNull;
    if (target == null || target.id == _activeTenantId) return;
    _activeTenantId = target.id;
    _plan = PlanSelection(id: target.plan, billing: _plan.billing);
    _business = _business.copyWith(
      name: target.name,
      city: target.city,
      phone: target.phone,
      address: target.id == 't1'
          ? 'Bd de la Corniche, Ain Diab'
          : 'Av. Fal Ould Oumeir, Agdal',
    );
    toast('Switched workspace to ${target.name}', ToastTone.info);
    notifyListeners();
  }

  // ── Arrival Verification (QR + PIN) ─────────────────────────────────────────

  Map<String, BookingVerificationPass> _buildInitialPasses(
    List<Booking> bookings,
    int nowMs,
  ) {
    final map = <String, BookingVerificationPass>{};
    for (final b in bookings) {
      if (b.status == BookingStatus.confirmed && b.source == BookingSource.app) {
        final p = _pitches.firstWhere((x) => x.id == b.pitchId);
        final hashSeed = b.id.codeUnits.fold<int>(17, (a, c) => a * 31 + c);
        final pinNum = (hashSeed.abs() * 73 + 1942) % 9000 + 1000;
        final tokenHex = List<String>.generate(
          24,
          (i) => ((hashSeed + i * 97) & 0xFF).toRadixString(16).padLeft(2, '0'),
        ).join();
        map[b.id] = BookingVerificationPass(
          credentialId: 'cred-${b.id}',
          bookingId: b.id,
          tenantId: p.tenantId,
          qrToken: 'pgqr_$tokenHex',
          pin: '$pinNum',
          expiresAt: nowMs + 7 * 86400000,
        );
      }
    }
    return map;
  }

  String _randomQrToken() {
    final bytes = List<String>.generate(
      24,
      (_) => _rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return 'pgqr_$bytes';
  }

  String _randomPin() {
    final len = Env.verificationPinLength.clamp(4, 6);
    final buf = StringBuffer();
    for (var i = 0; i < len; i++) {
      buf.write(_rng.nextInt(10));
    }
    return buf.toString();
  }

  BookingVerificationPass _issuePassInternal(
    Booking b,
    int nowMs, {
    int rotationCount = 0,
  }) {
    final p = pitchById(b.pitchId);
    final pass = BookingVerificationPass(
      credentialId: newId('cred'),
      bookingId: b.id,
      tenantId: p.tenantId,
      qrToken: _randomQrToken(),
      pin: _randomPin(),
      expiresAt: nowMs + 7 * 86400000,
      rotationCount: rotationCount,
    );
    _passes = {..._passes, b.id: pass};
    return pass;
  }

  BookingVerificationPass? passForBooking(String bookingId) {
    final b = _bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null ||
        b.status != BookingStatus.confirmed ||
        b.source != BookingSource.app) {
      return null;
    }
    final existing = _passes[bookingId];
    if (existing != null && existing.isActive) return existing;
    return null;
  }

  List<BookingVerificationPass> activePassesForScanner({bool currentVenueOnly = true}) {
    final out = <BookingVerificationPass>[];
    for (final b in _bookings) {
      if (b.status != BookingStatus.confirmed) continue;
      final pass = _passes[b.id];
      if (pass == null || !pass.isActive) continue;
      if (currentVenueOnly && pass.tenantId != _activeTenantId) continue;
      out.add(pass);
    }
    return out;
  }

  BookingVerificationPass? rotateBookingPass(
    String bookingId, {
    Role actor = Role.player,
    String? reason,
  }) {
    final b = _bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null || b.status != BookingStatus.confirmed) {
      toast('QR pass can only be rotated on confirmed bookings', ToastTone.error);
      return null;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final current = _passes[bookingId];
    if (current != null && current.isLocked(now)) {
      toast('Pass is temporarily locked due to failed PIN attempts', ToastTone.error);
      return null;
    }
    final nextCount = (current?.rotationCount ?? 0) + 1;
    if (nextCount > 5) {
      toast('Rotation limit reached (max 5 per hour)', ToastTone.error);
      return null;
    }

    final fresh = _issuePassInternal(b, now, rotationCount: nextCount);
    final p = pitchById(b.pitchId);
    if (actor != Role.player && b.customer.id == seedMe.id) {
      _notify(
        audience: NoticeAudience.player,
        type: NoticeType.passRotated,
        title: 'Arrival QR & PIN rotated',
        body:
            '${p.name} refreshed your booking pass. Open your booking details to view the new code.',
        bookingId: b.id,
      );
    }
    _log(
      actor.name,
      '${actor == Role.player ? b.customer.name : _business.name} rotated arrival pass for ${b.code}',
    );
    toast('New QR & PIN issued · previous pass revoked');
    notifyListeners();
    return fresh;
  }

  QrPinVerifyOutcome verifyBookingQrPin({
    required String qrToken,
    required String pin,
    required Role actor,
  }) {
    final trimmedQr = qrToken.trim();
    final trimmedPin = pin.trim();
    final now = DateTime.now().millisecondsSinceEpoch;

    if (trimmedQr.isEmpty) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.verificationFailed,
        message: 'Scan or enter a valid SIR TL3B QR token.',
      );
    }

    BookingVerificationPass? matched;
    for (final pass in _passes.values) {
      if (pass.qrToken == trimmedQr) {
        matched = pass;
        break;
      }
    }

    if (matched == null) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.verificationFailed,
        message: 'Invalid or rotated QR pass. Ask the player to refresh their pass.',
      );
    }

    if (matched.tenantId != _activeTenantId) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.verificationFailed,
        message: 'FORBIDDEN · This booking belongs to another venue workspace.',
      );
    }

    final b = _bookings.where((x) => x.id == matched!.bookingId).firstOrNull;
    if (b == null) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.invalidState,
        message: 'Booking record not found.',
      );
    }
    final p = pitchById(b.pitchId);

    if (matched.usedAt != null || b.status == BookingStatus.checkedIn) {
      return QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.alreadyUsed,
        message: 'This arrival pass has already been used for check-in.',
        booking: b,
        pitch: p,
      );
    }

    if (matched.revokedAt != null) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.verificationFailed,
        message: 'This QR pass was revoked. Ask the player for their latest pass.',
      );
    }

    if (b.status != BookingStatus.confirmed) {
      return QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.invalidState,
        message: 'Only confirmed bookings can be checked in (current: ${b.status.key}).',
      );
    }

    if (matched.isLocked(now)) {
      return QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.locked,
        message: 'Pass locked after ${Env.verificationMaxPinAttempts} wrong PIN attempts. Use manual check-in after ID verification or wait 10 min.',
        attemptsLeft: 0,
        lockedUntil: matched.lockedUntil,
      );
    }

    if (matched.expiresAt <= now) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.expired,
        message: 'This QR pass has expired.',
      );
    }

    final maxAttempts = Env.verificationMaxPinAttempts;
    if (trimmedPin != matched.pin) {
      final attempts = matched.failedAttempts + 1;
      if (attempts >= maxAttempts) {
        final lockUntil = now + 10 * 60000;
        _passes = {
          ..._passes,
          b.id: matched.copyWith(
            failedAttempts: attempts,
            lockedUntil: lockUntil,
          ),
        };
        notifyListeners();
        return QrPinVerifyOutcome(
          isVerified: false,
          result: VerificationAttemptResult.locked,
          message: '5 wrong PIN attempts · credential locked for 10 minutes.',
          attemptsLeft: 0,
          lockedUntil: lockUntil,
        );
      } else {
        final left = maxAttempts - attempts;
        _passes = {
          ..._passes,
          b.id: matched.copyWith(failedAttempts: attempts, clearLock: true),
        };
        notifyListeners();
        return QrPinVerifyOutcome(
          isVerified: false,
          result: VerificationAttemptResult.verificationFailed,
          message: 'Incorrect PIN · $left attempt${left == 1 ? '' : 's'} remaining.',
          attemptsLeft: left,
        );
      }
    }

    // Success: consume pass + check in atomically
    _passes = {
      ..._passes,
      b.id: matched.copyWith(usedAt: now, clearLock: true),
    };
    Booking? checkedInBooking;
    _bookings = _bookings.map((x) {
      if (x.id != b.id) return x;
      checkedInBooking = x.copyWith(
        status: BookingStatus.checkedIn,
        paymentCollected: true,
        verificationMethod: VerificationMethod.qrPin,
        timeline: [
          ...x.timeline,
          TimelineEntry(label: 'Verified arrival via QR + PIN', at: now),
        ],
      );
      return checkedInBooking!;
    }).toList();

    if (b.customer.id == seedMe.id) {
      _notify(
        audience: NoticeAudience.player,
        type: NoticeType.checkin,
        title: 'QR + PIN check-in verified',
        body: 'Checked in at ${p.name} (${b.time}). Have a great game!',
        bookingId: b.id,
      );
    }
    _log(
      actor.name,
      '${actor == Role.staff ? 'Reda (staff)' : _business.name} verified QR + PIN for ${b.customer.name} · ${p.name}',
    );
    toast('Verified ${b.customer.name} via QR + PIN');
    notifyListeners();

    return QrPinVerifyOutcome(
      isVerified: true,
      result: VerificationAttemptResult.success,
      message: 'Arrival verified · ${b.customer.name} checked in',
      booking: checkedInBooking ?? b,
      pitch: p,
    );
  }

  // ── Attendance Disputes & Fair Reliability ──────────────────────────────────

  AttendanceDispute? disputeForBooking(String bookingId) {
    for (final d in _disputes) {
      if (d.bookingId == bookingId) return d;
    }
    return null;
  }

  AttendanceDispute? openAttendanceDispute({
    required String bookingId,
    required String reason,
  }) {
    final b = _bookings.where((x) => x.id == bookingId).firstOrNull;
    final cleanReason = reason.trim();
    if (b == null || b.status != BookingStatus.noShow) {
      toast('Only no-show bookings can be disputed', ToastTone.error);
      return null;
    }
    if (cleanReason.length < 5) {
      toast('Please describe what happened (at least 5 characters)', ToastTone.error);
      return null;
    }
    final existing = disputeForBooking(bookingId);
    if (existing != null &&
        (existing.status == DisputeStatus.open ||
            existing.status == DisputeStatus.accepted)) {
      toast('A dispute already exists for this booking', ToastTone.error);
      return null;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final p = pitchById(b.pitchId);
    final d = AttendanceDispute(
      id: newId('d'),
      code: 'DSP-${1045 + _disputes.length}',
      tenantId: p.tenantId,
      bookingId: b.id,
      playerId: b.customer.id,
      playerName: b.customer.name,
      reason: cleanReason,
      status: DisputeStatus.open,
      createdAt: now,
    );
    _disputes = [d, ..._disputes.where((x) => x.bookingId != bookingId)];
    _bookings = _bookings
        .map((x) => x.id == bookingId
            ? x.copyWith(
                timeline: [
                  ...x.timeline,
                  TimelineEntry(label: 'No-show dispute submitted', at: now),
                ],
              )
            : x)
        .toList();

    if (p.tenantId == _activeTenantId || p.tenantId == ownerTenantId) {
      _notify(
        audience: NoticeAudience.owner,
        type: NoticeType.dispute,
        title: 'No-show dispute opened',
        body: '${b.customer.name} disputed no-show on ${p.name} (${relDay(b.date)} ${b.time}).',
        bookingId: b.id,
      );
    }
    _log('player', '${b.customer.name} opened no-show dispute ${d.code} · ${p.name}');
    toast('Dispute submitted · excluded from reliability while under review');
    notifyListeners();
    return d;
  }

  void resolveAttendanceDispute({
    required String disputeId,
    required DisputeStatus decision,
    String? note,
    required Role actor,
  }) {
    if (decision == DisputeStatus.open) return;
    final target = _disputes.where((x) => x.id == disputeId).firstOrNull;
    if (target == null || target.status != DisputeStatus.open) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final reviewer = actor == Role.admin
        ? 'Platform Admin'
        : actor == Role.staff
            ? 'Salma (Manager)'
            : _business.name;
    final cleanNote =
        (note != null && note.trim().isNotEmpty) ? note.trim() : null;

    _disputes = _disputes
        .map((d) => d.id == disputeId
            ? d.copyWith(
                status: decision,
                reviewedBy: reviewer,
                reviewedAt: now,
                resolutionNote: cleanNote,
              )
            : d)
        .toList();

    _bookings = _bookings
        .map((b) => b.id == target.bookingId
            ? b.copyWith(
                timeline: [
                  ...b.timeline,
                  TimelineEntry(
                    label: decision == DisputeStatus.accepted
                        ? 'No-show dispute accepted · excused from reliability'
                        : 'No-show dispute declined by reviewer',
                    at: now,
                  ),
                ],
              )
            : b)
        .toList();

    if (target.playerId == seedMe.id) {
      _notify(
        audience: NoticeAudience.player,
        type: NoticeType.dispute,
        title: decision == DisputeStatus.accepted
            ? 'No-show dispute accepted'
            : 'No-show dispute reviewed',
        body: decision == DisputeStatus.accepted
            ? 'Your attendance dispute (${target.code}) was accepted and removed from your reliability record.'
            : 'Your attendance dispute (${target.code}) was declined${cleanNote != null ? ': $cleanNote' : '.'}',
        bookingId: target.bookingId,
      );
    }
    _log(
      actor.name,
      '$reviewer ${decision.name} attendance dispute ${target.code} (${target.playerName})',
    );
    toast(
      decision == DisputeStatus.accepted
          ? 'Dispute accepted · no-show excused'
          : 'Dispute rejected',
      decision == DisputeStatus.accepted ? ToastTone.success : ToastTone.info,
    );
    notifyListeners();
  }

  PlayerReliability reliabilityForPlayer({
    String? playerId,
    String? playerName,
  }) {
    final targetId = playerId ?? _profile.id;
    final targetName = playerName ?? _profile.name;
    final mine = _bookings
        .where((b) =>
            b.customer.id == targetId || b.customer.name == targetName)
        .toList();

    final completed =
        mine.where((b) => b.status == BookingStatus.completed).length;
    var eligibleNoShows = 0;
    var openDisputed = 0;
    var excused = 0;

    for (final b in mine.where((x) => x.status == BookingStatus.noShow)) {
      final disp = disputeForBooking(b.id);
      if (disp == null || disp.status == DisputeStatus.rejected) {
        eligibleNoShows++;
      } else if (disp.status == DisputeStatus.open) {
        openDisputed++;
      } else if (disp.status == DisputeStatus.accepted) {
        excused++;
      }
    }

    final cancelled =
        mine.where((b) => b.status == BookingStatus.cancelled).length;
    final sample = completed + eligibleNoShows;
    final minSample = Env.reliabilityMinSample;
    final rate = sample > 0 ? (completed * 100.0) / sample : null;

    return PlayerReliability(
      playerId: targetId,
      playerName: targetName,
      completedGames: completed,
      eligibleNoShows: eligibleNoShows,
      openDisputedNoShows: openDisputed,
      excusedNoShows: excused,
      playerCancelledBookings: cancelled,
      eligibleSampleSize: sample,
      hasMinimumSample: sample >= minSample,
      attendanceRate: rate,
    );
  }

  String describe(Booking b) =>
      '${pitchById(b.pitchId).name} · ${fmtDate(b.date)} · ${b.time}–${endTime(b.time, b.duration)}';
}
