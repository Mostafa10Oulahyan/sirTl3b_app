import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/audio/app_sound_service.dart';
import '../core/calls/webrtc_engine.dart';
import '../core/env/env.dart';
import '../core/i18n/app_l10n.dart';
import '../core/notifications/local_notification_service.dart';
import '../core/utils/format.dart';
import '../data/models.dart';
import '../data/repositories/supabase_marketplace_repository.dart';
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
  AppStore({bool? useMockData}) : _useMockData = useMockData ?? Env.useMockData {
    final t0 = DateTime.now().millisecondsSinceEpoch;
    _hours = List<DayHours>.generate(
      weekdays.length,
      (i) => DayHours(
        on: true,
        open: i >= 5 ? '08:00' : '09:00',
        close: '00:00',
      ),
    );

    if (_useMockData) {
      _pitches = buildSeedPitches(t0);
      _bookings = buildSeedBookings(t0);
      _reviews = buildSeedReviews(t0);
      _notices = buildSeedNotices(t0);
      _staff = buildSeedStaff();
      _tenants = List<Tenant>.from(seedTenants);
      _disputes = buildSeedDisputes(t0);
      _passes = _buildInitialPasses(_bookings, t0);
      _favorites = ['p1', 'p4'];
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
      _closures = [
        Closure(id: 'c1', date: dayKey(9), label: 'Eid al-Adha'),
        Closure(id: 'c2', date: dayKey(10), label: 'Eid al-Adha'),
      ];
      _profile = seedMe;
      _business = const BusinessSettingsData(
        name: 'Atlas Sports Group',
        email: 'contact@atlas-sports.ma',
        city: 'Casablanca',
        address: 'Bd de la Corniche, Ain Diab',
        autoAccept: false,
        policy: '6h',
      );
      _activeTenantId = ownerTenantId;
    } else {
      // Production mode: ZERO static/fake seed data. All records come from Supabase.
      _pitches = <Pitch>[];
      _bookings = <Booking>[];
      _reviews = <Review>[];
      _notices = <Notice>[];
      _staff = <StaffMember>[];
      _tenants = <Tenant>[];
      _disputes = <AttendanceDispute>[];
      _passes = <String, BookingVerificationPass>{};
      _favorites = <String>[];
      _blocks = <BlockSlot>[];
      _activity = <ActivityEvent>[];
      _closures = <Closure>[];
      _profile = const PlayerProfile(
        id: '',
        name: 'Player',
        email: '',
        emailVerified: false,
        city: '',
        position: 'Midfielder',
      );
      _business = const BusinessSettingsData(
        name: '',
        email: '',
        city: '',
        address: '',
        autoAccept: false,
        policy: '6h',
      );
      _activeTenantId = '';
    }
  }

  final bool _useMockData;
  bool get isProductionMode => !_useMockData;

  SupabaseMarketplaceRepository? _repo;
  AuthorizationContext? _authContext;
  bool _isLoadingData = false;
  String? _dataError;
  PlayerReliability? _serverReliability;
  double? _userLat;
  double? _userLng;
  Uint8List? _localAvatarBytes;
  List<PendingTenantInvitation> _pendingInvitations = const [];
  String? _pendingInviteToken;
  TenantCallSettings _tenantCallSettings = const TenantCallSettings();
  BookingCallSession? _activeCall;
  WebRtcAudioEngine? _webrtc;
  RealtimeChannel? _callChannel;

  bool get isLoadingData => _isLoadingData;
  String? get dataError => _dataError;
  AuthorizationContext? get authContext => _authContext;
  double? get userLat => _userLat;
  double? get userLng => _userLng;
  Uint8List? get localAvatarBytes => _localAvatarBytes;
  List<PendingTenantInvitation> get pendingInvitations => _pendingInvitations;
  String? get pendingInviteToken => _pendingInviteToken;
  TenantCallSettings get tenantCallSettings => _tenantCallSettings;
  BookingCallSession? get activeCall => _activeCall;

  void setPendingInviteToken(String? token) {
    final cleaned = token?.trim();
    _pendingInviteToken =
        (cleaned == null || cleaned.isEmpty) ? null : cleaned;
    notifyListeners();
  }

  /// Number of active workspaces currently owned by this user.
  int get ownedTenantCount => _useMockData
      ? ownerWorkspaces.length
      : authorizedWorkspaces.where((w) => w.isOwner).length;

  /// Maximum workspaces allowed by the owner's highest active subscription plan:
  /// Starter = 1, Pro = 3, Business = 10.
  int get maxOwnedTenants {
    if (_useMockData) return planById(_plan.id).maxTenants;
    final owned = authorizedWorkspaces.where((w) => w.isOwner).toList();
    if (owned.isEmpty) return 1;
    var best = 1;
    for (final w in owned) {
      final limit = planById(w.planId).maxTenants;
      if (limit > best) best = limit;
    }
    return best;
  }

  bool get canCreateAnotherTenant =>
      ownedTenantCount == 0 || ownedTenantCount < maxOwnedTenants;

  /// Non-owner active staff count + open pending invitations (matches DB seat rule).
  int get usedStaffSeats =>
      _staff.where((m) => !m.isOwner && m.status == StaffStatus.active).length +
      _pendingInvitations.length;
  bool get isPlatformAdmin =>
      _useMockData || (_authContext?.isPlatformAdmin ?? false);
  List<AuthorizedWorkspace> get authorizedWorkspaces =>
      _authContext?.workspaces ?? const <AuthorizedWorkspace>[];

  AuthorizedWorkspace? get activeWorkspace {
    for (final w in authorizedWorkspaces) {
      if (w.tenantId == _activeTenantId) return w;
    }
    return authorizedWorkspaces.firstOrNull;
  }

  /// Authoritative experience gate:
  /// - Player: available to every authenticated user.
  /// - Owner: requires an active `owner` membership in `tenant_members`.
  /// - Staff: requires an active membership in `tenant_members`.
  /// - Super Admin: verified strictly server-side from `platform_admins`.
  bool canAccessRole(Role r) {
    if (_useMockData) return true;
    return switch (r) {
      Role.player => true,
      Role.owner => _authContext?.canAccessOwner ?? false,
      Role.staff => _authContext?.canAccessStaff ?? false,
      Role.admin => _authContext?.isPlatformAdmin ?? false,
    };
  }

  /// Checks effective PostgreSQL permission returned by `my_tenant_permissions(p_tenant_id)`.
  bool hasTenantPermission(String permission) {
    if (_useMockData) return true;
    return activeWorkspace?.hasPermission(permission) ?? false;
  }

  List<Role> get authorizedRoles => [
        Role.player,
        if (canAccessRole(Role.owner)) Role.owner,
        if (canAccessRole(Role.staff)) Role.staff,
        if (canAccessRole(Role.admin)) Role.admin,
      ];

  int _uid = 100;
  int _toastCounter = 0;
  final Random _rng = Random();

  String newId(String prefix) => '$prefix${++_uid}';

  Role _role = Role.player;
  late String _activeTenantId;
  late List<Pitch> _pitches;
  late List<Booking> _bookings;
  late List<Review> _reviews;
  late List<Notice> _notices;
  late List<StaffMember> _staff;
  late List<Tenant> _tenants;
  late List<AttendanceDispute> _disputes;
  late Map<String, BookingVerificationPass> _passes;
  late List<String> _favorites;
  late List<BlockSlot> _blocks;
  late List<ActivityEvent> _activity;
  late PlayerProfile _profile;
  late BusinessSettingsData _business;
  PlanSelection _plan = const PlanSelection(
    id: PlanId.starter,
    billing: BillingCycle.monthly,
  );
  AppFlags _flags = const AppFlags();
  List<ToastMessage> _toasts = const [];
  NavRequest? _navRequest;
  PlayerAppSettings _settings = const PlayerAppSettings();
  late List<DayHours> _hours;
  late List<Closure> _closures;
  RealtimeChannel? _incomingCallChannel;
  Timer? _incomingCallPollTimer;
  Timer? _activeCallPollTimer;
  Timer? _liveSyncTimer;
  bool _isSyncing = false;
  bool _pendingSilentResync = false;
  bool _handlingAccountRemoval = false;
  String? _userSelectedLocale;
  Map<String, List<DayHours>> _pitchWeeklyHours = <String, List<DayHours>>{};
  Map<String, List<Closure>> _pitchClosures = <String, List<Closure>>{};
  String? _listeningIncomingProfileId;
  final Set<String> _processedSignalIds = <String>{};
  final Set<String> _dismissedCallIds = <String>{};
  final Set<String> _serverSyncedPassIds = <String>{};
  final Set<String> _loadingPassIds = <String>{};
  final Set<String> _seenNoticeIds = <String>{};
  bool _noticesSeeded = false;
  final List<Map<String, dynamic>> _pendingRemoteCandidates =
      <Map<String, dynamic>>[];
  bool _remoteDescriptionSet = false;
  bool _answeringOffer = false;

  bool get useMockData => _useMockData;
  Role get role => _role;
  String get activeTenantId => _activeTenantId;
  Tenant get activeTenant {
    for (final t in _tenants) {
      if (t.id == _activeTenantId) return t;
    }
    if (_tenants.isNotEmpty) return _tenants.first;
    return const Tenant(
      id: '',
      name: 'Workspace',
      owner: '',
      email: '',
      city: 'Casablanca',
      plan: PlanId.starter,
      pitches: 0,
      bookings: 0,
      registered: '',
      status: TenantStatus.active,
    );
  }

  List<Tenant> get ownerWorkspaces {
    if (_useMockData) {
      return _tenants.where((t) => t.id == 't1' || t.id == 't2').toList();
    }
    final allowedIds = authorizedWorkspaces
        .where((w) => w.isOwner)
        .map((w) => w.tenantId)
        .toSet();
    return _tenants.where((t) => allowedIds.contains(t.id)).toList();
  }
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
  String get localeCode => AppL10n.normalize(_profile.locale);
  bool get isRtl => localeCode == 'ar';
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
    if (!canAccessRole(r)) {
      toast('You do not have permission to access ${r.name} workspace.', ToastTone.error);
      return;
    }
    _role = r;
    if (r == Role.owner && activeWorkspace != null) {
      _flags = _flags.copyWith(ownerOnboarded: true);
    } else if (r == Role.staff && activeWorkspace != null) {
      _flags = _flags.copyWith(staffAuthed: true);
    } else if (r == Role.admin && isPlatformAdmin) {
      _flags = _flags.copyWith(adminAuthed: true);
    }
    notifyListeners();
  }

  void go(Role r, String target) {
    if (!canAccessRole(r)) return;
    _role = r;
    _navRequest = NavRequest(
      role: r,
      target: target,
      n: DateTime.now().microsecondsSinceEpoch,
    );
    notifyListeners();
  }

  /// Restores user language & notification/privacy settings from local storage
  /// so preferences apply immediately at launch before network sync completes.
  Future<void> restoreLocalPreferences() async {
    if (Env.appEnv == 'test') return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLoc = prefs.getString('sirtl3b_locale');
      if (savedLoc != null && const {'en', 'fr', 'ar'}.contains(savedLoc)) {
        _userSelectedLocale = savedLoc;
        _profile = _profile.copyWith(locale: savedLoc);
        _settings = _settings.copyWith(language: AppL10n.labelFor(savedLoc));
      }
      final rawSettings = prefs.getString('sirtl3b_player_settings');
      if (rawSettings != null && rawSettings.isNotEmpty) {
        final m = jsonDecode(rawSettings) as Map<String, dynamic>;
        _settings = _settings.copyWith(
          bookingUpdates: m['bookingUpdates'] is bool
              ? m['bookingUpdates'] as bool
              : _settings.bookingUpdates,
          reminders: m['reminders'] is bool
              ? m['reminders'] as bool
              : _settings.reminders,
          promos: m['promos'] is bool ? m['promos'] as bool : _settings.promos,
          publicProfile: m['publicProfile'] is bool
              ? m['publicProfile'] as bool
              : _settings.publicProfile,
          location: m['location'] is bool
              ? m['location'] as bool
              : _settings.location,
        );
      }
      notifyListeners();
    } catch (_) {}
  }

  /// Loads all real data from Supabase PostgreSQL for the authenticated Clerk user.
  /// Never silently falls back to mock data if a production query fails.
  /// Pass `silent: true` for real-time / background refreshes so the UI updates
  /// seamlessly with zero loading flicker and no manual page refresh.
  Future<void> loadFromSupabase(
    SupabaseMarketplaceRepository repo, {
    bool silent = false,
  }) async {
    _repo = repo;
    if (_useMockData) return;

    if (_isSyncing) {
      _pendingSilentResync = true;
      return;
    }
    _isSyncing = true;

    if (!silent) {
      _isLoadingData = true;
      _dataError = null;
      notifyListeners();
    }

    try {
      // On silent live syncs, check whether the user's Supabase profile or
      // Clerk session was deleted externally BEFORE calling
      // `fetchAuthorizationContext()` (which invokes `get_my_auth_profile` and
      // would recreate a deleted row).
      if (silent && _profile.id.isNotEmpty) {
        final status = await repo.checkProfileStatus(_profile.id);
        if (!status.exists || !status.isActive) {
          _isSyncing = false;
          _pendingSilentResync = false;
          unawaited(_triggerExternalAccountRemoval(fromSupabase: true));
          return;
        }
        if (onVerifyClerkSessionAlive != null) {
          final alive = await onVerifyClerkSessionAlive!();
          if (!alive) {
            _isSyncing = false;
            _pendingSilentResync = false;
            unawaited(_triggerExternalAccountRemoval(fromSupabase: false));
            return;
          }
        }
      }

      final ctx = await repo.fetchAuthorizationContext();
      _authContext = ctx;

      if (ctx != null) {
        final details = await repo.fetchPlayerProfileDetails(ctx.profileId);
        final hasSavedCity =
            details.city != null && details.city!.trim().isNotEmpty;
        final resolvedLocale = _userSelectedLocale ?? ctx.locale;
        _profile = PlayerProfile(
          id: ctx.profileId,
          clerkUserId: ctx.clerkUserId,
          username: ctx.username,
          avatarUrl: details.avatarUrl ?? ctx.avatarUrl,
          name: details.displayName ?? ctx.displayName,
          email: ctx.email,
          emailVerified: ctx.emailVerified,
          city: details.city ?? _profile.city,
          position: _profile.position,
          bio: details.bio ?? _profile.bio,
          preferredFormat: details.preferredFormat ?? _profile.preferredFormat,
          visibility: details.visibility,
          locale: resolvedLocale,
        );
        _settings = _settings.copyWith(
          language: AppL10n.labelFor(resolvedLocale),
          publicProfile: details.visibility == 'public',
        );
        // Require first-time profile setup when `player_profiles.city` has not been set yet.
        _flags = _flags.copyWith(playerProfileCompleted: hasSavedCity);

        if (ctx.workspaces.isNotEmpty) {
          if (_activeTenantId.isEmpty ||
              !ctx.workspaces.any((w) => w.tenantId == _activeTenantId)) {
            _activeTenantId = ctx.workspaces.first.tenantId;
          }
          final w = activeWorkspace!;
          _plan = PlanSelection(id: w.planId, billing: _plan.billing);
          _business = _business.copyWith(name: w.tenantName);
          _tenants = ctx.workspaces
              .map(
                (ws) => Tenant(
                  id: ws.tenantId,
                  name: ws.tenantName,
                  owner: ws.tenantSlug,
                  email: ctx.email,
                  city: 'Morocco',
                  plan: ws.planId,
                  pitches: 0,
                  bookings: 0,
                  registered: '',
                  status: ws.tenantStatus,
                ),
              )
              .toList();
          _flags = _flags.copyWith(
            ownerOnboarded: ctx.canAccessOwner,
            staffAuthed: ctx.canAccessStaff,
            adminAuthed: ctx.isPlatformAdmin,
          );
        } else {
          _flags = _flags.copyWith(
            ownerOnboarded: false,
            staffAuthed: false,
            adminAuthed: ctx.isPlatformAdmin,
          );
        }

        // Enforce role authorization if current role is no longer allowed.
        if (!canAccessRole(_role)) {
          _role = Role.player;
        }
      }

      // 1. Public marketplace pitches via `search_pitches` RPC.
      final marketPitches = await repo.searchPitches(limit: 100);
      final mergedPitches = <String, Pitch>{
        for (final p in marketPitches) p.id: p,
      };

      // 2. Auto-expire any past pending/confirmed/checked-in bookings, then load
      // player bookings, reliability & notifications.
      final mergedBookings = <String, Booking>{};
      if (ctx != null) {
        await repo.expirePastBookings();
        final playerBookings = await repo.fetchPlayerBookings(
          profileId: ctx.profileId,
          playerName: ctx.displayName,
          playerEmail: ctx.email,
        );
        for (final b in playerBookings) {
          mergedBookings[b.id] = b;
        }
        _serverReliability = await repo.fetchPlayerReliability(
          ctx.profileId,
          playerName: ctx.displayName,
        );
        final memberTenantIds =
            ctx.workspaces.map((w) => w.tenantId).toSet();
        final fetchedNotices = await repo.fetchNotifications(
          ctx.profileId,
          memberTenantIds: memberTenantIds,
        );
        if (!_noticesSeeded) {
          for (final n in fetchedNotices) {
            _seenNoticeIds.add(n.id);
          }
          _noticesSeeded = true;
        } else {
          for (final n in fetchedNotices) {
            if (_seenNoticeIds.add(n.id) && !n.read) {
              final snippet = n.body.trim().isNotEmpty
                  ? '${n.title} · ${n.body.trim()}'
                  : n.title;
              toast(snippet, ToastTone.info);
              unawaited(
                LocalNotificationService.instance.showGeneralNotification(
                  uniqueId: n.id,
                  title: n.title,
                  body: n.body,
                  payload: n.bookingId,
                ),
              );
            }
          }
        }
        _notices = fetchedNotices;

        // Subscribe to Supabase Realtime for live updates across all tables.
        repo.subscribeToUserRealtime(
          profileId: ctx.profileId,
          tenantId: _activeTenantId,
          onBookingChanged: () => unawaited(refreshSilent()),
          onNotificationChanged: () => unawaited(refreshSilent()),
          onWorkspaceDataChanged: () => unawaited(refreshSilent()),
          onAccountRemoved: () =>
              unawaited(_triggerExternalAccountRemoval(fromSupabase: true)),
        );
        // Listen for live incoming booking voice calls (Realtime + 2s poll).
        _startIncomingCallListener(ctx.profileId);
        // Keep Owner, Staff, and Player workspaces synced live with zero refresh.
        _startLiveSyncTimer();
      }

      // 3. Active tenant workspace data (Owner / Staff).
      if (_activeTenantId.isNotEmpty && activeWorkspace != null) {
        final tPitches = await repo.fetchTenantPitches(_activeTenantId);
        for (final p in tPitches) {
          mergedPitches[p.id] = p;
        }
        if (hasTenantPermission('view_bookings')) {
          final tBookings = await repo.fetchTenantBookings(_activeTenantId);
          for (final b in tBookings) {
            mergedBookings[b.id] = b;
          }
        }
        try {
          _staff = await repo.listTenantMembers(_activeTenantId);
        } catch (_) {}
        try {
          _pendingInvitations =
              await repo.listTenantInvitations(_activeTenantId);
        } catch (_) {}
        try {
          _tenantCallSettings =
              await repo.fetchTenantCallSettings(_activeTenantId);
        } catch (_) {}
        try {
          _disputes = await repo.fetchTenantDisputes(_activeTenantId);
        } catch (_) {}
        try {
          final ts = await repo.fetchTenantSettings(_activeTenantId);
          if (ts != null) {
            _business = _business.copyWith(
              autoAccept: ts.autoAccept,
              policy: ts.policy,
            );
          }
        } catch (_) {}
      }

      // 3b. Hydrate weekly working hours (`pitch_opening_hours`) & custom
      // holidays (`pitch_opening_exceptions`) for ALL visible pitches so both
      // Owners and Players immediately see 24/7 hours, early-morning slots,
      // and closed holiday dates.
      final allPitchIds = mergedPitches.keys.toList();
      if (allPitchIds.isNotEmpty) {
        final schedule = await repo.fetchOpeningScheduleForPitches(allPitchIds);
        _pitchWeeklyHours = schedule.weeklyByPitch;
        _pitchClosures = schedule.closuresByPitch;

        if (_activeTenantId.isNotEmpty) {
          final tenantPitchIds = mergedPitches.values
              .where((p) => p.tenantId == _activeTenantId)
              .map((p) => p.id)
              .toList();
          for (final pid in tenantPitchIds) {
            final wk = _pitchWeeklyHours[pid];
            if (wk != null && wk.length == 7) {
              _hours = List<DayHours>.from(wk);
              break;
            }
          }
          final tenantClosuresByDate = <String, Closure>{};
          for (final pid in tenantPitchIds) {
            for (final c in (_pitchClosures[pid] ?? const <Closure>[])) {
              tenantClosuresByDate.putIfAbsent(c.date, () => c);
            }
          }
          _closures = tenantClosuresByDate.values.toList()
            ..sort((a, b) => a.date.compareTo(b.date));
        }
      }

      // 4. Super Admin platform data (only if verified in `platform_admins`).
      if (ctx?.isPlatformAdmin == true) {
        try {
          _tenants = await repo.fetchAdminTenants();
        } catch (_) {}
      }

      _pitches = mergedPitches.values.toList();
      _bookings = mergedBookings.values.toList();
      _dataError = null;
    } catch (e) {
      if (!silent) {
        _dataError = 'Unable to load data from Supabase: $e';
      }
    } finally {
      _isSyncing = false;
      if (!silent) {
        _isLoadingData = false;
      }
      notifyListeners();
      if (_pendingSilentResync) {
        _pendingSilentResync = false;
        final nextRepo = _repo;
        if (nextRepo != null && !_useMockData) {
          unawaited(loadFromSupabase(nextRepo, silent: true));
        }
      }
    }
  }

  void _startLiveSyncTimer() {
    if (_useMockData || _repo == null || Env.appEnv == 'test') return;
    if (_liveSyncTimer != null) return;
    _liveSyncTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => unawaited(refreshSilent()),
    );
  }

  void _stopLiveSyncTimer() {
    _liveSyncTimer?.cancel();
    _liveSyncTimer = null;
  }

  Future<void> refreshSilent() async {
    final repo = _repo;
    if (repo == null || _useMockData) return;
    await loadFromSupabase(repo, silent: true);
  }

  Future<void> retrySync() async {
    final repo = _repo;
    if (repo == null || _useMockData) return;
    await loadFromSupabase(repo);
  }

  void clearSessionData() {
    _stopLiveSyncTimer();
    _stopIncomingCallListener();
    _cleanupWebRtc();
    _activeCall = null;
    _dismissedCallIds.clear();
    _serverSyncedPassIds.clear();
    _loadingPassIds.clear();
    _seenNoticeIds.clear();
    _noticesSeeded = false;
    _repo?.unsubscribeRealtime();
    _authContext = null;
    _serverReliability = null;
    _localAvatarBytes = null;
    _userLat = null;
    _userLng = null;
    _pendingInvitations = const [];
    _tenantCallSettings = const TenantCallSettings();
    _dataError = null;
    _role = Role.player;
    _flags = const AppFlags();
    if (!_useMockData) {
      _pitches = <Pitch>[];
      _bookings = <Booking>[];
      _reviews = <Review>[];
      _notices = <Notice>[];
      _staff = <StaffMember>[];
      _tenants = <Tenant>[];
      _disputes = <AttendanceDispute>[];
      _passes = <String, BookingVerificationPass>{};
      _favorites = <String>[];
      _blocks = <BlockSlot>[];
      _activity = <ActivityEvent>[];
      _pitchWeeklyHours = <String, List<DayHours>>{};
      _pitchClosures = <String, List<Closure>>{};
      _closures = <Closure>[];
      _activeTenantId = '';
      final savedLocale = _userSelectedLocale ?? _profile.locale;
      _profile = PlayerProfile(
        id: '',
        name: 'Player',
        email: '',
        emailVerified: false,
        city: '',
        position: 'Midfielder',
        locale: savedLocale,
      );
      _business = const BusinessSettingsData(
        name: '',
        email: '',
        city: '',
        address: '',
        autoAccept: false,
        policy: '6h',
      );
    }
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

  Pitch pitchById(String id) =>
      maybePitchById(id) ??
      Pitch(
        id: id,
        name: 'Football Pitch',
        city: 'Casablanca',
        area: '',
        address: '',
        format: PitchFormat.f5v5,
        surface: 'Artificial Turf',
        price: 200,
        peakPrice: 250,
        weekendPrice: 250,
        peakFrom: 18,
        rating: 0,
        reviewCount: 0,
        distance: 0,
        images: const [],
        facilities: const [],
        open: '08:00',
        close: '23:00',
        description: '',
        status: PitchStatus.published,
        tenantId: '',
        x: 50,
        y: 50,
      );

  Pitch? maybePitchById(String id) {
    for (final p in _pitches) {
      if (p.id == id) return p;
    }
    return null;
  }

  DayHoursResult dayHours(String pitchId, String date) {
    final p = pitchById(pitchId);

    // 1. Check pitch-specific or active-tenant custom holiday / closed date first.
    final pitchClosed = _pitchClosures[pitchId];
    if (pitchClosed != null) {
      for (final c in pitchClosed) {
        if (c.date == date) {
          return DayHoursResult(
            open: 0,
            close: 1440,
            closed: true,
            reason: c.label,
          );
        }
      }
    }
    if (p.tenantId == _activeTenantId) {
      for (final c in _closures) {
        if (c.date == date) {
          return DayHoursResult(
            open: 0,
            close: 1440,
            closed: true,
            reason: c.label,
          );
        }
      }
    }

    // 2. Live Supabase per-weekday opening hours (`pitch_opening_hours`).
    if (!_useMockData) {
      final weekly = _pitchWeeklyHours[pitchId] ??
          (p.tenantId == _activeTenantId ? _hours : null);
      if (weekly != null && weekly.length == 7) {
        final d = weekly[weekdayIdx(date)];
        if (!d.on) {
          return DayHoursResult(
            open: 0,
            close: 0,
            closed: true,
            reason: 'Closed on ${fmtDate(date, weekdayOnly: true)}s',
          );
        }
        final isDay24h =
            d.open == '00:00' && (d.close == '00:00' || d.close == '24:00');
        if (isDay24h) {
          return const DayHoursResult(
            open: 0,
            close: 1440,
            closed: false,
            reason: '',
          );
        }
        final open = toMin(d.open);
        final close = toMin(d.close, isClose: true);
        return DayHoursResult(
          open: open,
          close: close,
          closed: close <= open,
          reason: close <= open ? 'No opening hours set' : '',
        );
      }
    }

    if (p.is24Hours) {
      if (_useMockData && p.tenantId == _activeTenantId) {
        final d = _hours[weekdayIdx(date)];
        if (!d.on) {
          return DayHoursResult(
            open: 0,
            close: 0,
            closed: true,
            reason: 'Closed on ${fmtDate(date, weekdayOnly: true)}s',
          );
        }
      }
      return const DayHoursResult(
        open: 0,
        close: 1440,
        closed: false,
        reason: '',
      );
    }

    var open = toMin(p.open);
    var close = toMin(p.close, isClose: true);
    if (_useMockData && p.tenantId == _activeTenantId) {
      final d = _hours[weekdayIdx(date)];
      if (!d.on) {
        return DayHoursResult(
          open: open,
          close: close,
          closed: true,
          reason: 'Closed on ${fmtDate(date, weekdayOnly: true)}s',
        );
      }
      final isDay24h =
          d.open == '00:00' && (d.close == '00:00' || d.close == '24:00');
      if (!isDay24h) {
        open = max(open, toMin(d.open));
        close = min(close, toMin(d.close, isClose: true));
      }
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
    final slotStart = _slotDateTime(date, time);
    final slotEnd = slotStart.add(const Duration(hours: 1));
    for (final x in _bookings) {
      if (x.id == ignoreId ||
          x.pitchId != pitchId ||
          !_activeStatuses.contains(x.status)) {
        continue;
      }
      final bStart = _slotDateTime(x.date, x.time);
      final bEnd = bStart.add(Duration(minutes: x.duration.clamp(60, 720)));
      if (slotStart.isBefore(bEnd) && slotEnd.isAfter(bStart)) {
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
    final steps = (duration / 60).ceil().clamp(1, 12);
    var curDate = date;
    var curHour = hourOf(time);
    for (var i = 0; i < steps; i++) {
      final t = '${curHour.toString().padLeft(2, '0')}:00';
      if (slotState(pitchId, curDate, t) != SlotState.available) {
        return false;
      }
      curHour += 1;
      if (curHour >= 24) {
        curHour = 0;
        curDate = addDays(curDate, 1);
      }
    }
    return true;
  }

  final Set<String> _loadingReviewPitchIds = <String>{};

  bool isReviewsLoading(String pitchId) =>
      _loadingReviewPitchIds.contains(pitchId);

  /// Fetches real verified player reviews for a pitch from Supabase (`get_pitch_reviews`
  /// RPC + table fallback) and merges them into `_reviews`.
  Future<List<Review>> loadReviewsForPitch(
    String pitchId, {
    bool forceRefresh = false,
  }) async {
    if (_useMockData || _repo == null || pitchId.trim().isEmpty) {
      return _reviews.where((r) => r.pitchId == pitchId && !r.flagged).toList();
    }
    if (!forceRefresh && _loadingReviewPitchIds.contains(pitchId)) {
      return _reviews.where((r) => r.pitchId == pitchId && !r.flagged).toList();
    }
    _loadingReviewPitchIds.add(pitchId);
    notifyListeners();
    try {
      final fetched = await _repo!.fetchPitchReviews(pitchId);
      final others = _reviews.where((r) => r.pitchId != pitchId).toList();
      _reviews = [...fetched, ...others];
      return fetched;
    } catch (_) {
      return _reviews.where((r) => r.pitchId == pitchId && !r.flagged).toList();
    } finally {
      _loadingReviewPitchIds.remove(pitchId);
      notifyListeners();
    }
  }

  int availableCount(String pitchId, [String? date]) {
    final d = date ?? dayKey(0);
    return slotsFor(pitchId, d)
        .where((t) => slotState(pitchId, d, t) == SlotState.available)
        .length;
  }

  DateTime _slotDateTime(String date, String time) {
    final dp = date.split('-');
    final tp = time.split(':');
    final y = dp.isNotEmpty ? int.tryParse(dp[0]) ?? DateTime.now().year : DateTime.now().year;
    final m = dp.length > 1 ? int.tryParse(dp[1]) ?? DateTime.now().month : DateTime.now().month;
    final d = dp.length > 2 ? int.tryParse(dp[2]) ?? DateTime.now().day : DateTime.now().day;
    final hh = tp.isNotEmpty ? int.tryParse(tp[0]) ?? 18 : 18;
    final mm = tp.length > 1 ? int.tryParse(tp[1]) ?? 0 : 0;
    return DateTime(y, m, d, hh, mm);
  }

  /// Creates a booking and persists it directly to Supabase (`create_booking` RPC)
  /// when running in live mode so owners see it immediately and QR/calls work.
  Future<Booking> createBookingLive({
    required String pitchId,
    required String date,
    required String time,
    required int duration,
    required int price,
    required String name,
  }) async {
    if (_useMockData || _repo == null) {
      return createBooking(
        pitchId: pitchId,
        date: date,
        time: time,
        duration: duration,
        price: price,
        name: name,
      );
    }

    final p = pitchById(pitchId);
    final startAt = _slotDateTime(date, time);
    final endAt = startAt.add(Duration(minutes: duration));
    final raw = await _repo!.createBooking(
      pitchId: pitchId,
      startAt: startAt,
      endAt: endAt,
      source: 'mobile_app',
      playerId: _profile.id.isNotEmpty ? _profile.id : null,
      note: 'Booked by $name',
    );

    final id = (raw['id'] ?? raw['booking_id'] ?? newId('b')).toString();
    final statusStr = (raw['status'] ?? 'pending').toString();
    final status = statusStr == 'confirmed'
        ? BookingStatus.confirmed
        : BookingStatus.pending;
    final cleanCode = id.replaceAll('-', '').toUpperCase();
    final code = cleanCode.length >= 4
        ? 'PG-${cleanCode.substring(cleanCode.length - 4)}'
        : bookingCode();
    final now = DateTime.now().millisecondsSinceEpoch;

    final b = Booking(
      id: id,
      code: code,
      pitchId: pitchId,
      date: date,
      time: time,
      duration: duration,
      price: (raw['total_price'] is num)
          ? (raw['total_price'] as num).round()
          : price,
      customer: BookingCustomer(
        name: name,
        email: _profile.email,
        id: _profile.id,
      ),
      status: status,
      source: BookingSource.app,
      paymentCollected: false,
      timeline: [
        TimelineEntry(label: 'Booking requested', at: now),
        if (status == BookingStatus.confirmed)
          TimelineEntry(label: 'Auto-confirmed by venue', at: now),
      ],
      createdAt: now,
    );
    _bookings = [b, ..._bookings.where((x) => x.id != b.id)];
    // Always prepare an arrival QR + PIN pass for the booking (fetched from
    // Supabase when confirmed, or issued locally so the player sees their pass).
    await loadPassForBooking(id);
    if (p.tenantId.isNotEmpty) {
      unawaited(
        _repo!.triggerRemotePush(
          tenantId: p.tenantId,
          title: status == BookingStatus.confirmed
              ? 'New confirmed booking'
              : 'New booking request',
          body: '$name booked ${p.name} · ${relDay(date)} at $time.',
          type: 'booking_requested',
          bookingId: id,
        ),
      );
    }
    _log('player', '$name requested ${p.name} · ${relDay(date)} $time');
    notifyListeners();
    return b;
  }

  Booking createBooking({
    required String pitchId,
    required String date,
    required String time,
    required int duration,
    required int price,
    required String name,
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
      customer: BookingCustomer(
        name: name,
        email: _profile.email,
        id: _profile.id,
      ),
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
    BookingStatus.expired: 'Expired · Match time passed',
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

    if (b.customer.id == _profile.id) {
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

    final staffLabel =
        _useMockData ? 'Reda (staff)' : '${_profile.name} (staff)';
    final who = actor == Role.player
        ? b.customer.name
        : actor == Role.staff
            ? staffLabel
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

    if (!_useMockData && _repo != null) {
      final repo = _repo!;
      unawaited(() async {
        try {
          switch (status) {
            case BookingStatus.confirmed:
              await repo.confirmBooking(id);
              unawaited(
                repo.triggerRemotePush(
                  recipientUserId: b.customer.id,
                  title: 'Booking confirmed · QR pass ready',
                  body:
                      '${p.name} confirmed your match · ${relDay(b.date)} at ${b.time}.',
                  type: 'booking_confirmed',
                  bookingId: id,
                ),
              );
            case BookingStatus.rejected:
              await repo.rejectBooking(id);
              unawaited(
                repo.triggerRemotePush(
                  recipientUserId: b.customer.id,
                  title: 'Booking declined',
                  body:
                      '${p.name} could not accept ${relDay(b.date)} at ${b.time}.',
                  type: 'booking_rejected',
                  bookingId: id,
                ),
              );
            case BookingStatus.cancelled:
              await repo.cancelBooking(id);
              if (actor == Role.player) {
                unawaited(
                  repo.triggerRemotePush(
                    tenantId: p.tenantId,
                    title: 'Booking cancelled',
                    body:
                        '${b.customer.name} cancelled ${p.name} · ${relDay(b.date)} ${b.time}.',
                    type: 'booking_cancelled',
                    bookingId: id,
                  ),
                );
              } else {
                unawaited(
                  repo.triggerRemotePush(
                    recipientUserId: b.customer.id,
                    title: 'Booking cancelled by venue',
                    body:
                        '${p.name} cancelled ${relDay(b.date)} at ${b.time}.',
                    type: 'booking_cancelled',
                    bookingId: id,
                  ),
                );
              }
            case BookingStatus.completed:
              await repo.completeBooking(id, cashAmount: b.price.toDouble());
              unawaited(
                repo.triggerRemotePush(
                  recipientUserId: b.customer.id,
                  title: 'Match completed · Rate ${p.name}',
                  body: 'Thanks for playing! Leave a quick review in SIR TL3B.',
                  type: 'review_reminder',
                  bookingId: id,
                ),
              );
            case BookingStatus.checkedIn:
              await repo.recordAttendance(bookingId: id, status: 'checked_in');
              unawaited(
                repo.triggerRemotePush(
                  recipientUserId: b.customer.id,
                  title: 'Checked in at ${p.name}',
                  body: 'Your arrival was recorded at reception. Enjoy your match!',
                  type: 'booking_checked_in',
                  bookingId: id,
                ),
              );
            case BookingStatus.noShow:
              await repo.recordAttendance(bookingId: id, status: 'no_show');
              unawaited(
                repo.triggerRemotePush(
                  recipientUserId: b.customer.id,
                  title: 'Marked as no-show',
                  body:
                      '${p.name} marked ${relDay(b.date)} ${b.time} as no-show.',
                  type: 'booking_no_show_recorded',
                  bookingId: id,
                ),
              );
            case BookingStatus.expired:
              await repo.expirePastBookings();
            case BookingStatus.pending:
              break;
          }
        } catch (e) {
          toast('Sync error: $e', ToastTone.error);
          await retrySync();
        }
      }());
    }
  }

  Booking addWalkIn({
    required String pitchId,
    required String date,
    required String time,
    required int duration,
    required int price,
    required String name,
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
      '${actor == Role.staff ? (_useMockData ? 'Reda' : _profile.name) : _business.name} registered walk-in $name · ${pitchById(pitchId).name} $time',
    );
    notifyListeners();

    if (!_useMockData && _repo != null) {
      final repo = _repo!;
      final startAt = _slotDateTime(date, time);
      final endAt = startAt.add(Duration(minutes: duration));
      unawaited(() async {
        try {
          final created = await repo.createBooking(
            pitchId: pitchId,
            startAt: startAt,
            endAt: endAt,
            source: 'walk_in',
            guestName: name,
          );
          final realId = (created['id'] ?? '').toString();
          if (realId.isNotEmpty) {
            if (paid) {
              try {
                await repo.recordCashPayment(
                  bookingId: realId,
                  amount: price.toDouble(),
                );
                await repo.recordAttendance(
                  bookingId: realId,
                  status: 'checked_in',
                );
              } catch (_) {}
            }
            _bookings = _bookings
                .map(
                  (x) => x.id == b.id
                      ? Booking(
                          id: realId,
                          code: x.code,
                          pitchId: x.pitchId,
                          date: x.date,
                          time: x.time,
                          duration: x.duration,
                          price: x.price,
                          customer: x.customer,
                          status: x.status,
                          source: x.source,
                          paymentCollected: x.paymentCollected,
                          timeline: x.timeline,
                          createdAt: x.createdAt,
                          reviewed: x.reviewed,
                          verificationMethod: x.verificationMethod,
                        )
                      : x,
                )
                .toList();
            notifyListeners();
          }
        } catch (e) {
          toast('Walk-in sync error: $e', ToastTone.error);
        }
      }());
    }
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
    if (!_useMockData && _repo != null && bookingId != null) {
      final repo = _repo!;
      unawaited(() async {
        try {
          await repo.submitReview(
            bookingId: bookingId,
            rating: rating,
            comment: text,
          );
          if (p.tenantId.isNotEmpty) {
            unawaited(
              repo.triggerRemotePush(
                tenantId: p.tenantId,
                title: 'New $rating★ review',
                body: '${_profile.name} reviewed ${p.name}.',
                type: 'new_review',
                bookingId: bookingId,
              ),
            );
          }
        } catch (e) {
          toast('Review sync error: $e', ToastTone.error);
        }
      }());
    }
  }

  void setDayHours(List<int> days, {bool? on, String? open, String? close}) {
    _hours = [
      for (var i = 0; i < _hours.length; i++)
        if (days.contains(i))
          _hours[i].copyWith(on: on, open: open, close: close)
        else
          _hours[i],
    ];
    final tenantPitchIds = _pitches
        .where((p) => p.tenantId == _activeTenantId)
        .map((p) => p.id)
        .toList();
    for (final pid in tenantPitchIds) {
      _pitchWeeklyHours[pid] = List<DayHours>.from(_hours);
    }
    if (open != null || close != null) {
      final firstOpen = _hours.where((d) => d.on).firstOrNull;
      if (firstOpen != null) {
        _pitches = _pitches
            .map(
              (p) => p.tenantId == _activeTenantId
                  ? p.copyWith(open: firstOpen.open, close: firstOpen.close)
                  : p,
            )
            .toList();
      }
    }
    _log(
      'owner',
      '${_business.name} updated opening hours (${days.map((i) => weekdays[i]).join(', ')})',
    );
    notifyListeners();

    if (!_useMockData &&
        _repo != null &&
        _activeTenantId.isNotEmpty &&
        tenantPitchIds.isNotEmpty) {
      final repo = _repo!;
      final snapshot = List<DayHours>.from(_hours);
      unawaited(() async {
        try {
          await repo.saveTenantOpeningHours(
            tenantId: _activeTenantId,
            pitchIds: tenantPitchIds,
            hours: snapshot,
          );
        } catch (e) {
          toast('Hours sync error: $e', ToastTone.error);
        }
      }());
    }
  }

  void addClosure(String date, String label) {
    final created = Closure(id: newId('c'), date: date, label: label);
    final list = [
      ..._closures.where((x) => x.date != date),
      created,
    ]..sort((a, b) => a.date.compareTo(b.date));
    _closures = list;

    final tenantPitchIds = _pitches
        .where((p) => p.tenantId == _activeTenantId)
        .map((p) => p.id)
        .toList();
    for (final pid in tenantPitchIds) {
      final existing = _pitchClosures[pid] ?? const <Closure>[];
      _pitchClosures[pid] = [
        ...existing.where((x) => x.date != date),
        created,
      ]..sort((a, b) => a.date.compareTo(b.date));
    }

    _log('owner', '${_business.name} closed the venue on ${fmtDate(date)} · $label');
    notifyListeners();

    if (!_useMockData &&
        _repo != null &&
        _activeTenantId.isNotEmpty &&
        tenantPitchIds.isNotEmpty) {
      final repo = _repo!;
      unawaited(() async {
        try {
          await repo.saveTenantClosure(
            tenantId: _activeTenantId,
            pitchIds: tenantPitchIds,
            date: date,
            reason: label,
            createdBy: _profile.id.isNotEmpty ? _profile.id : null,
          );
        } catch (e) {
          toast('Holiday save error: $e', ToastTone.error);
        }
      }());
    }
  }

  void removeClosure(String id) {
    final target = _closures.where((c) => c.id == id).firstOrNull;
    _closures = _closures.where((c) => c.id != id).toList();
    if (target != null) {
      final tenantPitchIds = _pitches
          .where((p) => p.tenantId == _activeTenantId)
          .map((p) => p.id)
          .toList();
      for (final pid in tenantPitchIds) {
        final existing = _pitchClosures[pid];
        if (existing != null) {
          _pitchClosures[pid] =
              existing.where((c) => c.date != target.date).toList();
        }
      }
    }
    notifyListeners();

    if (!_useMockData &&
        _repo != null &&
        _activeTenantId.isNotEmpty &&
        target != null) {
      final repo = _repo!;
      unawaited(() async {
        try {
          await repo.deleteTenantClosure(
            tenantId: _activeTenantId,
            date: target.date,
          );
        } catch (e) {
          toast('Could not reopen day in DB: $e', ToastTone.error);
        }
      }());
    }
  }

  void setFlag({
    bool? playerAuthed,
    bool? playerProfileCompleted,
    bool? ownerOnboarded,
    bool? staffAuthed,
    bool? adminAuthed,
  }) {
    _flags = _flags.copyWith(
      playerAuthed: playerAuthed,
      playerProfileCompleted: playerProfileCompleted,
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
    if (!_useMockData && _repo != null && _activeTenantId.isNotEmpty) {
      unawaited(
        _repo!
            .replyToReview(
              tenantId: _activeTenantId,
              reviewId: id,
              responderId: _profile.id,
              body: reply,
            )
            .catchError((e) => toast('Reply sync error: $e', ToastTone.error)),
      );
    }
  }

  void moderateReview(String id, bool remove) {
    _reviews = remove
        ? _reviews.where((r) => r.id != id).toList()
        : _reviews
            .map((r) => r.id == id ? r.copyWith(flagged: false) : r)
            .toList();
    notifyListeners();
    if (!_useMockData && _repo != null) {
      unawaited(
        _repo!
            .adminModerateReview(
              reviewId: id,
              status: remove ? 'removed' : 'approved',
            )
            .catchError((e) => toast('Moderation sync error: $e', ToastTone.error)),
      );
    }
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

  /// Uploads a real pitch photo to Supabase Storage (`pitch-images` bucket).
  Future<({String storagePath, String publicUrl})> uploadPitchPhoto({
    required String pitchKey,
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    if (_useMockData || _repo == null) {
      return (storagePath: '', publicUrl: AppImages.casablanca);
    }
    return _repo!.uploadPitchImage(
      tenantId: _activeTenantId,
      pitchKey: pitchKey,
      bytes: bytes,
      extension: extension,
    );
  }

  /// Saves a pitch with its real map coordinates (`lat`, `lng`) and uploaded photos
  /// to Supabase (`public.pitches` & `public.pitch_images`), so players immediately
  /// see the marker on the MapTiler Explore map once published.
  Future<Pitch> savePitchToSupabase({
    required Pitch pitch,
    required bool isNew,
    required List<({String storagePath, String publicUrl})> uploadedImages,
    required bool submitForReview,
  }) async {
    if (_useMockData || _repo == null) {
      savePitch(pitch, isNew);
      return pitch;
    }

    final saved = await _repo!.upsertPitch(
      pitch: pitch.copyWith(tenantId: _activeTenantId),
      isNew: isNew,
      uploadedImages: uploadedImages,
      submitForReview: submitForReview,
    );
    _pitches = isNew
        ? [saved, ..._pitches]
        : _pitches.map((x) => x.id == saved.id ? saved : x).toList();
    notifyListeners();
    return saved;
  }

  void updatePitch(String id, Pitch Function(Pitch current) updater) {
    Pitch? updated;
    _pitches = _pitches.map((x) {
      if (x.id == id) {
        updated = updater(x);
        return updated!;
      }
      return x;
    }).toList();
    notifyListeners();
    if (!_useMockData &&
        _repo != null &&
        updated != null &&
        _activeTenantId.isNotEmpty) {
      final savedPitch = updated!;
      unawaited(
        _repo!
            .savePitchPricing(tenantId: _activeTenantId, pitch: savedPitch)
            .catchError((e) => toast('Pricing sync error: $e', ToastTone.error)),
      );
    }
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
    if (!_useMockData && _repo != null) {
      unawaited(
        _repo!
            .adminReviewPitch(
              pitchId: id,
              approve: status == PitchStatus.published,
            )
            .catchError((e) => toast('Review sync error: $e', ToastTone.error)),
      );
    }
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
    final isPlayerOnly =
        !canAccessRole(Role.owner) && !canAccessRole(Role.staff);
    _notices = _notices
        .map(
          (n) => (n.audience == audience ||
                  (audience == NoticeAudience.player && isPlayerOnly))
              ? n.copyWith(read: true)
              : n,
        )
        .toList();
    notifyListeners();
    if (!_useMockData && _repo != null && _profile.id.isNotEmpty) {
      unawaited(_repo!.markAllNotificationsRead(_profile.id));
    }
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
    if (!_useMockData && _repo != null && isPlatformAdmin) {
      final dbStatus = status == TenantStatus.suspended ? 'suspended' : 'active';
      unawaited(_repo!.adminSetTenantStatus(tenantId: id, status: dbStatus));
    }
  }

  void setTenantPlan(String id, PlanId planId) {
    _tenants = _tenants
        .map((t) => t.id == id ? t.copyWith(plan: planId) : t)
        .toList();
    notifyListeners();
  }

  Future<void> Function(String displayName, String? username)?
      onSyncProfileToClerk;
  Future<void> Function(Uint8List bytes, String extension)?
      onSyncAvatarToClerk;
  Future<void> Function({required bool fromSupabase})?
      onAccountRemovedExternally;
  Future<bool> Function()? onVerifyClerkSessionAlive;

  Future<void> _triggerExternalAccountRemoval({
    required bool fromSupabase,
  }) async {
    if (_handlingAccountRemoval) return;
    _handlingAccountRemoval = true;
    try {
      _stopLiveSyncTimer();
      _stopIncomingCallListener();
      _repo?.unsubscribeRealtime();
      if (onAccountRemovedExternally != null) {
        await onAccountRemovedExternally!(fromSupabase: fromSupabase);
      } else {
        clearSessionData();
      }
    } finally {
      _handlingAccountRemoval = false;
    }
  }

  void setProfile(PlayerProfile p) {
    _profile = p;
    notifyListeners();
  }

  /// Records the player's real GPS location & reverse-geocoded city, persisting
  /// the city to Supabase (`player_profiles.city` & `player_preferences.preferred_city`).
  Future<void> setUserLocation({
    required double lat,
    required double lng,
    String? city,
  }) async {
    _userLat = lat;
    _userLng = lng;
    final cleanCity = city?.trim() ?? '';
    if (cleanCity.isNotEmpty) {
      _profile = _profile.copyWith(city: cleanCity);
    }
    notifyListeners();

    if (!_useMockData &&
        _repo != null &&
        _profile.id.isNotEmpty &&
        cleanCity.isNotEmpty) {
      try {
        await _repo!.updatePlayerProfile(
          profileId: _profile.id,
          displayName: _profile.name,
          city: cleanCity,
        );
      } catch (_) {}
    }
  }

  void _syncSelfInStaffList({String? name, String? avatarUrl}) {
    if (_staff.isEmpty) return;
    final myId = _profile.id;
    final myEmail = _profile.email.trim().toLowerCase();
    final myMemberId = activeWorkspace?.memberId ?? '';
    _staff = _staff.map((m) {
      final matchesUser = myId.isNotEmpty && m.userId == myId;
      final matchesMember = myMemberId.isNotEmpty && m.id == myMemberId;
      final matchesEmail =
          myEmail.isNotEmpty && m.email.trim().toLowerCase() == myEmail;
      final matchesOwner =
          m.isOwner && canAccessRole(Role.owner) && !_useMockData;
      if (matchesUser || matchesMember || matchesEmail || matchesOwner) {
        return m.copyWith(
          name: (name != null && name.trim().isNotEmpty) ? name.trim() : null,
          avatarUrl: avatarUrl,
        );
      }
      return m;
    }).toList();
  }

  /// Uploads a player's avatar photo to Supabase Storage (`avatars` bucket) and
  /// updates `profiles.avatar_url` & `player_profiles.avatar_path`.
  Future<String?> uploadPlayerAvatar({
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    _localAvatarBytes = bytes;
    notifyListeners();

    if (_useMockData || _repo == null) {
      toast('Profile photo updated');
      return _profile.avatarUrl;
    }

    if (_profile.id.isEmpty) {
      final ctx = await _repo!.fetchAuthorizationContext();
      if (ctx != null) {
        _authContext = ctx;
        _profile = _profile.copyWith(
          clerkUserId: ctx.clerkUserId,
          email: ctx.email,
          emailVerified: ctx.emailVerified,
        );
      }
    }

    final targetId = _authContext?.profileId ?? _profile.id;
    if (targetId.isEmpty) {
      toast('Sign in and sync your profile before uploading a photo.', ToastTone.error);
      return null;
    }

    final url = await _repo!.uploadPlayerAvatar(
      profileId: targetId,
      bytes: bytes,
      extension: extension,
    );
    _profile = _profile.copyWith(avatarUrl: url);
    _syncSelfInStaffList(avatarUrl: url);
    notifyListeners();
    // Sync avatar image directly to Clerk (Web JS SDK or native `clerk_auth` SDK).
    var clerkSynced = false;
    String? clerkErr;
    if (onSyncAvatarToClerk != null) {
      try {
        await onSyncAvatarToClerk!(bytes, extension);
        clerkSynced = true;
      } catch (e) {
        clerkErr = e.toString().replaceFirst('Exception: ', '');
        debugPrint('Clerk avatar SDK sync failed, falling back to Edge Function: $e');
      }
    }
    if (!clerkSynced) {
      final mime = switch (extension.toLowerCase()) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
      try {
        await _repo!.syncProfileUpdateToClerkEdge(
          avatarBytes: bytes,
          avatarMimeType: mime,
        );
      } catch (_) {}
    }
    toast(
      clerkSynced
          ? 'Profile photo saved & synced to Clerk'
          : (clerkErr != null
              ? 'Photo saved in app · Clerk sync: $clerkErr'
              : 'Profile photo saved'),
    );
    return url;
  }

  /// Updates the player's profile in state AND persists editable fields
  /// to Supabase (`public.profiles`, `public.player_profiles`, `public.player_preferences`)
  /// and Clerk (`clerk.user.update` / `auth.updateUser`).
  /// Returns `true` when Clerk also accepted the profile sync.
  Future<bool> savePlayerProfile(PlayerProfile p) async {
    _profile = p;
    _syncSelfInStaffList(name: p.name, avatarUrl: p.avatarUrl);
    notifyListeners();
    var clerkSynced = false;
    String? clerkErr;
    if (!_useMockData && _repo != null && _profile.id.isNotEmpty) {
      try {
        await _repo!.updatePlayerProfile(
          profileId: _profile.id,
          displayName: p.name,
          city: p.city,
          bio: p.bio,
          visibility: p.visibility,
          locale: p.locale,
          preferredFormatCode: p.preferredFormat,
        );
      } catch (e) {
        toast('Could not save profile to Supabase: $e', ToastTone.error);
      }
      if (onSyncProfileToClerk != null) {
        try {
          await onSyncProfileToClerk!(p.name, p.username);
          clerkSynced = true;
        } catch (e) {
          clerkErr = e.toString().replaceFirst('Exception: ', '');
          debugPrint('Clerk profile SDK sync failed, falling back to Edge Function: $e');
        }
      }
      if (!clerkSynced) {
        try {
          await _repo!.syncProfileUpdateToClerkEdge(
            displayName: p.name,
            username: p.username,
          );
        } catch (_) {}
      }
      if (_activeTenantId.isNotEmpty) {
        unawaited(() async {
          try {
            _staff = await _repo!.listTenantMembers(_activeTenantId);
            notifyListeners();
          } catch (_) {}
        }());
      }
      if (clerkErr != null) {
        toast('Saved in Supabase · Clerk sync: $clerkErr', ToastTone.info);
      }
    }
    return clerkSynced;
  }

  /// Completes first-time player profile onboarding after account creation,
  /// persists all fields to Supabase, updates local state, and unlocks Home.
  Future<void> completePlayerProfileSetup({
    required String displayName,
    required String city,
    required String position,
    String? preferredFormat,
    String? bio,
    required String locale,
    required String visibility,
  }) async {
    final cleanName = displayName.trim();
    final cleanCity = city.trim();
    final cleanBio = bio?.trim();

    if (!_useMockData && _repo != null) {
      // Ensure auth context / profile_id is loaded before saving.
      if (_profile.id.isEmpty) {
        final ctx = await _repo!.fetchAuthorizationContext();
        if (ctx != null) {
          _authContext = ctx;
          _profile = PlayerProfile(
            id: ctx.profileId,
            clerkUserId: ctx.clerkUserId,
            username: ctx.username,
            avatarUrl: ctx.avatarUrl,
            name: cleanName,
            email: ctx.email,
            emailVerified: ctx.emailVerified,
            city: cleanCity,
            position: position,
            bio: cleanBio,
            preferredFormat: preferredFormat,
            visibility: visibility,
            locale: locale,
          );
        }
      }

      if (_profile.id.isNotEmpty) {
        await _repo!.updatePlayerProfile(
          profileId: _profile.id,
          displayName: cleanName,
          city: cleanCity,
          bio: cleanBio ?? '',
          visibility: visibility,
          locale: locale,
          preferredFormatCode: preferredFormat,
        );
      }
      if (onSyncProfileToClerk != null && cleanName.isNotEmpty) {
        var clerkSynced = false;
        try {
          await onSyncProfileToClerk!(cleanName, _profile.username);
          clerkSynced = true;
        } catch (e) {
          debugPrint('Clerk onboarding profile sync failed: $e');
        }
        if (!clerkSynced) {
          unawaited(
            _repo!.syncProfileUpdateToClerkEdge(
              displayName: cleanName,
              username: _profile.username,
            ),
          );
        }
      }
    }

    _profile = _profile.copyWith(
      name: cleanName,
      city: cleanCity,
      position: position,
      bio: cleanBio,
      preferredFormat: preferredFormat,
      visibility: visibility,
      locale: locale,
    );

    final langLabel = switch (locale) {
      'fr' => 'Français',
      'ar' => 'العربية',
      _ => 'English',
    };
    _settings = _settings.copyWith(language: langLabel);
    _flags = _flags.copyWith(playerProfileCompleted: true);
    notifyListeners();

    final firstName = cleanName.split(RegExp(r'\s+')).first;
    toast('Welcome to SIR TL3B, $firstName!');
  }

  void setBusiness(BusinessSettingsData b) {
    _business = b;
    _tenants = _tenants
        .map((t) => t.id == _activeTenantId ? t.copyWith(name: b.name) : t)
        .toList();
    notifyListeners();
    if (!_useMockData && _repo != null && _activeTenantId.isNotEmpty) {
      final hrs = b.policy == '2h' ? 2 : (b.policy == '6h' ? 6 : 24);
      unawaited(
        _repo!
            .saveBusinessSettings(
              tenantId: _activeTenantId,
              name: b.name,
              autoAccept: b.autoAccept,
              freeCancellationHours: hrs,
            )
            .catchError(
              (e) => toast('Settings sync error: $e', ToastTone.error),
            ),
      );
    }
  }

  void setSettings(PlayerAppSettings s) {
    final visChanged = s.publicProfile != _settings.publicProfile;
    _settings = s;
    if (visChanged) {
      _profile = _profile.copyWith(
        visibility: s.publicProfile ? 'public' : 'private',
      );
    }
    notifyListeners();
    if (Env.appEnv != 'test') {
      unawaited(() async {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'sirtl3b_player_settings',
            jsonEncode({
              'bookingUpdates': s.bookingUpdates,
              'reminders': s.reminders,
              'promos': s.promos,
              'publicProfile': s.publicProfile,
              'location': s.location,
            }),
          );
        } catch (_) {}
      }());
    }
    if (visChanged && !_useMockData && _repo != null && _profile.id.isNotEmpty) {
      unawaited(
        _repo!
            .updatePlayerVisibility(
              profileId: _profile.id,
              visibility: s.publicProfile ? 'public' : 'private',
            )
            .catchError((_) {}),
      );
    }
  }

  /// Exports a real JSON snapshot of the user's account, preferences, bookings,
  /// and reviews for GDPR/account portability.
  String exportMyDataJson() {
    final mine = _bookings.where((b) => b.customer.id == _profile.id).toList();
    final myReviews =
        _reviews.where((r) => r.author == _profile.name).toList();
    final payload = {
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'profile': {
        'id': _profile.id,
        'name': _profile.name,
        'email': _profile.email,
        'city': _profile.city,
        'position': _profile.position,
        'bio': _profile.bio,
        'visibility': _profile.visibility,
        'locale': _profile.locale,
      },
      'settings': {
        'booking_updates': _settings.bookingUpdates,
        'match_reminders': _settings.reminders,
        'offers_news': _settings.promos,
        'public_profile': _settings.publicProfile,
        'precise_location': _settings.location,
      },
      'bookings': [
        for (final b in mine)
          {
            'code': b.code,
            'pitch': pitchById(b.pitchId).name,
            'date': b.date,
            'time': b.time,
            'duration_min': b.duration,
            'price_dh': b.price,
            'status': b.status.key,
          },
      ],
      'reviews': [
        for (final r in myReviews)
          {
            'pitch': pitchById(r.pitchId).name,
            'rating': r.rating,
            'comment': r.text,
          },
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Permanently deletes the signed-in user's account in Supabase (and triggers
  /// Clerk deletion via Edge Function when deployed).
  Future<void> deleteOwnAccount() async {
    _stopLiveSyncTimer();
    _stopIncomingCallListener();
    _repo?.unsubscribeRealtime();
    if (!_useMockData && _repo != null && _profile.id.isNotEmpty) {
      try {
        await _repo!.deleteOwnAccount(profileId: _profile.id);
      } catch (e) {
        toast('Account deletion sync warning: $e', ToastTone.error);
      }
    }
  }

  /// Soft-deactivates the user's Supabase profile when confirming account deletion.
  Future<void> deactivateOwnAccount() async => deleteOwnAccount();

  /// Sends a real booking reminder / notification to a player (persisted to
  /// Supabase `public.notifications` so the player receives it live).
  Future<void> notifyPlayer({
    required String recipientId,
    required String recipientName,
    required String title,
    required String body,
    String? bookingId,
  }) async {
    if (!_useMockData &&
        _repo != null &&
        _activeTenantId.isNotEmpty &&
        recipientId.isNotEmpty &&
        recipientId.contains('-')) {
      try {
        await _repo!.sendPlayerNotification(
          recipientId: recipientId,
          tenantId: _activeTenantId,
          title: title,
          body: body,
          bookingId: bookingId,
        );
        unawaited(
          _repo!.triggerRemotePush(
            recipientUserId: recipientId,
            title: title,
            body: body,
            type: 'booking_reminder',
            bookingId: bookingId,
          ),
        );
        toast('Notification sent to $recipientName');
        return;
      } catch (e) {
        toast('Could not send notification: $e', ToastTone.error);
        return;
      }
    }
    _notify(
      audience: NoticeAudience.player,
      type: NoticeType.reminder,
      title: title,
      body: body,
      bookingId: bookingId,
    );
    notifyListeners();
    toast('Notification sent to $recipientName', ToastTone.info);
  }

  /// Switches the app language (`en`, `fr`, `ar`), flips RTL when Arabic,
  /// and persists `locale` to local storage & `public.profiles` in Supabase.
  Future<void> setLocale(String localeOrLabel) async {
    final code = AppL10n.normalize(localeOrLabel);
    final label = AppL10n.labelFor(code);
    _userSelectedLocale = code;
    _profile = _profile.copyWith(locale: code);
    _settings = _settings.copyWith(language: label);
    notifyListeners();

    if (Env.appEnv != 'test') {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('sirtl3b_locale', code);
      } catch (_) {}
    }

    if (!_useMockData && _repo != null) {
      try {
        var profileId = _profile.id;
        if (profileId.isEmpty) {
          final ctx = await _repo!.fetchAuthorizationContext();
          if (ctx != null) {
            _authContext = ctx;
            profileId = ctx.profileId;
          }
        }
        if (profileId.isNotEmpty) {
          await _repo!.updateLocale(profileId: profileId, locale: code);
        }
      } catch (e) {
        toast('Language changed locally (DB sync: $e)', ToastTone.info);
        return;
      }
    }
    toast('${AppL10n.t(code, 'settings.lang_saved')}: $label');
  }

  /// Creates a new Pitch Owner tenant workspace via PostgreSQL `public.create_tenant`,
  /// reloads authoritative memberships/permissions, and switches to the new Owner space.
  Future<void> createTenantWorkspace({
    required String name,
    required String slug,
    String planCode = 'starter',
  }) async {
    final cleanName = name.trim();
    final cleanSlug = slug
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9-]+'), '-')
        .replaceAll(RegExp(r'-{2,}'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

    if (cleanName.length < 2) {
      throw Exception('Workspace name must be at least 2 characters.');
    }
    if (cleanSlug.length < 2) {
      throw Exception('Workspace URL slug must be at least 2 characters.');
    }
    if (!canCreateAnotherTenant) {
      throw Exception(
        'Your current plan allows at most $maxOwnedTenants workspace${maxOwnedTenants == 1 ? '' : 's'}. Upgrade to Pro (up to 3) or Business (up to 10) to add another venue.',
      );
    }

    if (!_useMockData && _repo != null) {
      final result = await _repo!.createTenant(
        name: cleanName,
        slug: cleanSlug,
        planCode: planCode,
      );
      final createdId = (result['id'] ?? result['tenant_id'] ?? '').toString();
      if (createdId.isNotEmpty) {
        _activeTenantId = createdId;
      }
      await loadFromSupabase(_repo!);
      if (createdId.isNotEmpty &&
          authorizedWorkspaces.any((w) => w.tenantId == createdId)) {
        _activeTenantId = createdId;
      }
      if (canAccessRole(Role.owner)) {
        _role = Role.owner;
        _flags = _flags.copyWith(ownerOnboarded: true);
      }
      notifyListeners();
      toast('Workspace "$cleanName" created');
      return;
    }

    // Mock / test mode fallback (never used in production builds)
    final id = newId('t');
    _tenants = [
      Tenant(
        id: id,
        name: cleanName,
        owner: cleanSlug,
        email: _profile.email,
        city: _profile.city.isNotEmpty ? _profile.city : 'Morocco',
        plan: PlanId.starter,
        pitches: 0,
        bookings: 0,
        registered: 'Today',
        status: TenantStatus.active,
      ),
      ..._tenants,
    ];
    _activeTenantId = id;
    _business = _business.copyWith(name: cleanName);
    _flags = _flags.copyWith(ownerOnboarded: true);
    _role = Role.owner;
    notifyListeners();
    toast('Workspace "$cleanName" created');
  }

  /// Accepts a staff invitation token via PostgreSQL `public.accept_tenant_invitation`,
  /// reloads authoritative tenant permissions, and switches into the Staff space.
  Future<void> acceptStaffInvitation(String token) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) {
      throw Exception('Please enter your staff invitation code.');
    }

    if (!_useMockData && _repo != null) {
      final result = await _repo!.acceptTenantInvitation(cleanToken);
      final joinedTenantId = (result['tenant_id'] ?? '').toString();
      if (joinedTenantId.isNotEmpty) {
        _activeTenantId = joinedTenantId;
      }
      await loadFromSupabase(_repo!);
      if (joinedTenantId.isNotEmpty &&
          authorizedWorkspaces.any((w) => w.tenantId == joinedTenantId)) {
        _activeTenantId = joinedTenantId;
      }
      if (canAccessRole(Role.staff)) {
        _role = Role.staff;
        _flags = _flags.copyWith(staffAuthed: true);
      }
      notifyListeners();
      toast('Joined staff workspace');
      return;
    }

    // Mock / test mode fallback
    _flags = _flags.copyWith(staffAuthed: true);
    _role = Role.staff;
    notifyListeners();
    toast('Joined staff workspace');
  }

  static String _dbRoleForStaffRole(StaffRole r) => switch (r) {
        StaffRole.manager => 'manager',
        StaffRole.receptionist => 'receptionist',
        StaffRole.groundskeeper => 'staff',
      };

  static String _dbPermForPermKey(PermKey k) => switch (k) {
        PermKey.bookings => 'view_bookings',
        PermKey.requests => 'manage_bookings',
        PermKey.walkins => 'create_walkin_bookings',
        PermKey.checkin => 'record_attendance',
        PermKey.revenue => 'view_reports',
        PermKey.settings => 'manage_settings',
      };

  /// Creates a hashed single-use staff invitation in PostgreSQL (enforcing seat limits),
  /// triggers the `send-staff-invitation` Edge Function email, and returns the universal link.
  Future<PendingTenantInvitation> inviteStaffMember({
    required String email,
    required StaffRole role,
    String? baseUrl,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(cleanEmail)) {
      throw Exception('Enter a valid email address.');
    }
    final seatLimit = planById(_plan.id).staff;
    if (seatLimit < 90 && usedStaffSeats >= seatLimit) {
      throw Exception(
        'Staff seat limit reached ($usedStaffSeats / $seatLimit). Upgrade your plan to invite more staff.',
      );
    }

    final dbRole = _dbRoleForStaffRole(role);
    final origin = (baseUrl != null && baseUrl.trim().isNotEmpty)
        ? baseUrl.trim().replaceAll(RegExp(r'/+$'), '')
        : 'https://sirt3lb.app';

    if (!_useMockData && _repo != null) {
      final res = await _repo!.createTenantInvitation(
        tenantId: _activeTenantId,
        email: cleanEmail,
        role: dbRole,
      );
      final invId = (res['invitation_id'] ?? '').toString();
      final rawToken = (res['invitation_token'] ?? '').toString();
      final expiresRaw = res['invitation_expires_at']?.toString();
      final fallbackUrl =
          '$origin/invite/${Uri.encodeComponent(rawToken)}';

      // Trigger branded email delivery via Edge Function (gracefully falls back to shareable link)
      final emailRes = await _repo!.sendStaffInvitationEmail(
        tenantId: _activeTenantId,
        email: cleanEmail,
        role: dbRole,
        invitationToken: rawToken,
        invitationExpiresAt: expiresRaw,
        baseUrl: origin,
      );
      final inviteUrl = (emailRes['invite_url']?.toString().isNotEmpty ?? false)
          ? emailRes['invite_url'].toString()
          : fallbackUrl;

      final created = PendingTenantInvitation(
        id: invId,
        email: cleanEmail,
        role: role,
        status: 'pending',
        expiresAt: expiresRaw != null ? DateTime.tryParse(expiresRaw) : null,
        createdAt: DateTime.now(),
        inviteUrl: inviteUrl,
        rawToken: rawToken,
      );

      try {
        _pendingInvitations =
            await _repo!.listTenantInvitations(_activeTenantId);
      } catch (_) {
        _pendingInvitations = [created, ..._pendingInvitations];
      }
      notifyListeners();
      toast(
        emailRes['email_sent'] == true
            ? 'Invitation email sent to $cleanEmail'
            : 'Invitation link ready — share with $cleanEmail',
      );
      return created;
    }

    // Mock / test mode fallback
    final token = 'MOCK-${newId('inv')}';
    final created = PendingTenantInvitation(
      id: newId('inv'),
      email: cleanEmail,
      role: role,
      status: 'pending',
      expiresAt: DateTime.now().add(const Duration(days: 7)),
      createdAt: DateTime.now(),
      inviteUrl: '$origin/invite/$token',
      rawToken: token,
    );
    _pendingInvitations = [created, ..._pendingInvitations];
    notifyListeners();
    toast('Invitation sent to $cleanEmail');
    return created;
  }

  Future<void> revokeStaffInvitation(String invitationId) async {
    if (!_useMockData && _repo != null) {
      await _repo!.revokeTenantInvitation(invitationId);
    }
    _pendingInvitations =
        _pendingInvitations.where((i) => i.id != invitationId).toList();
    notifyListeners();
    toast('Invitation revoked', ToastTone.info);
  }

  Future<InvitationPreview> previewStaffInvitation(String token) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) {
      return const InvitationPreview(
        tenantName: 'Venue Workspace',
        role: StaffRole.groundskeeper,
        status: 'invalid',
        invitedEmailMasked: '***',
        emailMatchesCurrentUser: false,
        defaultPermissions: [],
      );
    }
    if (!_useMockData && _repo != null) {
      return _repo!.previewTenantInvitation(cleanToken);
    }
    // Mock / test mode preview
    final match = _pendingInvitations
        .where((i) => i.rawToken == cleanToken)
        .firstOrNull;
    if (match == null) {
      return const InvitationPreview(
        tenantName: 'Venue Workspace',
        role: StaffRole.groundskeeper,
        status: 'invalid',
        invitedEmailMasked: '***',
        emailMatchesCurrentUser: false,
        defaultPermissions: [],
      );
    }
    final defaults = defaultPermissionsForStaffRole(match.role);
    return InvitationPreview(
      invitationId: match.id,
      tenantId: _activeTenantId,
      tenantName: activeTenant.name,
      role: match.role,
      status: 'valid',
      expiresAt: match.expiresAt,
      invitedEmailMasked: match.email,
      emailMatchesCurrentUser:
          _profile.email.toLowerCase() == match.email.toLowerCase() &&
              _profile.emailVerified,
      defaultPermissions: defaults.entries
          .where((e) => e.value)
          .map((e) => _dbPermForPermKey(e.key))
          .toList(),
    );
  }

  /// Persists staff role & per-member permission overrides to Supabase (`set_member_role`
  /// & `set_staff_permission`). Passing `resetToDefaults: true` clears all custom overrides.
  Future<void> updateStaffMemberPermissions(
    StaffMember updated, {
    bool resetToDefaults = false,
  }) async {
    if (updated.isOwner) return;
    final defaults = defaultPermissionsForStaffRole(updated.role);
    final effective = resetToDefaults
        ? Map<PermKey, bool>.from(defaults)
        : Map<PermKey, bool>.from(updated.permissions);
    final overrides = <PermKey, bool>{};
    for (final k in PermKey.values) {
      final val = effective[k] ?? false;
      final def = defaults[k] ?? false;
      if (val != def) {
        overrides[k] = val;
      }
    }

    if (!_useMockData && _repo != null) {
      await _repo!.setMemberRole(updated.id, _dbRoleForStaffRole(updated.role));
      for (final k in PermKey.values) {
        final dbPerm = _dbPermForPermKey(k);
        final overrideVal = overrides.containsKey(k) ? overrides[k] : null;
        await _repo!.setStaffPermission(
          memberId: updated.id,
          permission: dbPerm,
          isGranted: overrideVal,
        );
      }
      try {
        _staff = await _repo!.listTenantMembers(_activeTenantId);
      } catch (_) {}
      notifyListeners();
      toast(resetToDefaults
          ? 'Permissions reset to ${updated.role.label} defaults'
          : 'Permissions saved');
      return;
    }

    final finalMember = updated.copyWith(
      permissions: effective,
      customOverrides: overrides,
    );
    _staff = _staff.map((m) => m.id == updated.id ? finalMember : m).toList();
    notifyListeners();
    toast(resetToDefaults
        ? 'Permissions reset to ${updated.role.label} defaults'
        : 'Permissions saved');
  }

  Future<void> revokeStaffMember(String memberId) async {
    final target = _staff.where((m) => m.id == memberId).firstOrNull;
    if (target == null || target.isOwner) return;
    if (!_useMockData && _repo != null) {
      await _repo!.revokeTenantMember(memberId);
      try {
        _staff = await _repo!.listTenantMembers(_activeTenantId);
      } catch (_) {}
      notifyListeners();
      toast('${target.name} removed from staff', ToastTone.info);
      return;
    }
    _staff = _staff.where((m) => m.id != memberId).toList();
    notifyListeners();
    toast('${target.name} removed from staff', ToastTone.info);
  }

  // ── BOOKING-BASED WEBRTC VOICE CALLING ─────────────────────────────────────

  /// Authoritative client-side visibility check mirroring PostgreSQL
  /// `public.can_call_booking` / `public.initiate_booking_call`:
  /// - Pending booking: Owner or Owner-authorized active Staff ONLY. Players CANNOT call.
  /// - Accepted booking (`confirmed` / `checkedIn`): Player <-> Owner / authorized Staff.
  /// - Refused / cancelled / completed / noShow: NO calls allowed.
  bool canActorCallBooking(Booking b, Role actor) {
    if (!Env.voiceCallsEnabled) return false;
    final callable = b.status == BookingStatus.confirmed ||
        b.status == BookingStatus.checkedIn;
    final pending = b.status == BookingStatus.pending;

    if (actor == Role.player) {
      return callable;
    }

    if (actor == Role.owner) {
      if (!canAccessRole(Role.owner)) return false;
      if (b.source == BookingSource.walkIn) return false;
      return pending || callable;
    }

    if (actor == Role.staff) {
      if (!canAccessRole(Role.staff)) return false;
      if (b.source == BookingSource.walkIn) return false;
      if (!pending && !callable) return false;
      // Owner operating in Staff view always retains call rights.
      final ws = activeWorkspace;
      if (ws?.isOwner == true) return true;
      final myMemberId = ws?.memberId ?? '';
      return myMemberId.isNotEmpty &&
          _tenantCallSettings.isMemberAuthorized(myMemberId);
    }

    return false;
  }

  /// Owner-only update of tenant call delegation settings (`owner_only` vs `owner_and_staff`).
  Future<void> saveTenantCallSettings({
    required CallDelegationMode mode,
    required List<String> authorizedMemberIds,
  }) async {
    if (!canAccessRole(Role.owner)) {
      throw Exception('Only the tenant owner can manage call permissions.');
    }
    final activeIds = _staff
        .where((m) =>
            !m.isOwner &&
            m.status == StaffStatus.active &&
            authorizedMemberIds.contains(m.id))
        .map((m) => m.id)
        .toList();

    if (!_useMockData && _repo != null && _activeTenantId.isNotEmpty) {
      _tenantCallSettings = await _repo!.saveTenantCallSettings(
        tenantId: _activeTenantId,
        mode: mode,
        authorizedMemberIds:
            mode == CallDelegationMode.ownerAndStaff ? activeIds : const [],
      );
    } else {
      _tenantCallSettings = TenantCallSettings(
        tenantId: _activeTenantId,
        mode: mode,
        authorizedMemberIds:
            mode == CallDelegationMode.ownerAndStaff ? activeIds : const [],
      );
    }
    notifyListeners();
    toast('Call settings saved');
  }

  /// Initiates a booking-scoped WebRTC voice call (enforcing booking status &
  /// delegation rules both client-side and server-side in PostgreSQL).
  Future<BookingCallSession> startBookingCall({
    required Booking booking,
    required Role actor,
  }) async {
    if (!canActorCallBooking(booking, actor)) {
      throw Exception(
        actor == Role.player && booking.status == BookingStatus.pending
            ? 'You can call the venue once your booking is accepted.'
            : 'Voice calling is not allowed for this booking.',
      );
    }

    final latestBooking =
        _bookings.where((x) => x.id == booking.id).firstOrNull ?? booking;
    final pitch = maybePitchById(latestBooking.pitchId);
    final pitchName = pitch?.name ?? 'Football Pitch';
    final peerName =
        actor == Role.player ? pitchName : latestBooking.customer.name;
    final slotRange =
        '${latestBooking.time}–${endTime(latestBooking.time, latestBooking.duration)}';
    final label = '${relDay(latestBooking.date)} · $slotRange';

    String callId = newId('call');
    String callerId = _profile.id;
    String calleeId = actor == Role.player
        ? (pitch?.tenantId ?? '')
        : booking.customer.id;
    final callerRole = switch (actor) {
      Role.owner => 'owner',
      Role.staff => 'staff',
      _ => 'player',
    };

    if (!_useMockData && _repo != null) {
      final row = await _repo!.initiateBookingCall(bookingId: booking.id);
      callId = (row['id'] ?? callId).toString();
      callerId = (row['caller_id'] ?? callerId).toString();
      calleeId = (row['callee_id'] ?? calleeId).toString();
    }

    _cleanupWebRtc();
    _webrtc = createWebRtcAudioEngine();

    _activeCall = BookingCallSession(
      id: callId,
      bookingId: booking.id,
      tenantId: pitch?.tenantId ?? _activeTenantId,
      callerId: callerId,
      calleeId: calleeId,
      callerRole: callerRole,
      peerName: peerName,
      pitchName: pitchName,
      bookingLabel: label,
      status: BookingCallStatus.ringing,
      isIncoming: false,
      startedAt: DateTime.now(),
    );
    notifyListeners();

    final initRes = await _webrtc!.initialize(
      iceServers: Env.webrtcIceServers,
      onIceCandidate: (cand) {
        if (!_useMockData && _repo != null && _activeCall != null) {
          unawaited(
            _repo!
                .sendBookingCallSignal(
                  callId: _activeCall!.id,
                  signalType: 'ice_candidate',
                  payload: cand,
                )
                .catchError((_) {}),
          );
        }
      },
      onConnectionState: (state) {
        if (_activeCall != null) {
          _activeCall = _activeCall!.copyWith(connectionState: state);
          notifyListeners();
        }
      },
    );

    if (!initRes.ok) {
      await endActiveCall();
      throw Exception(
        initRes.error ?? 'Microphone access is required for voice calls.',
      );
    }

    final offer = await _webrtc!.createOffer();
    if (!_useMockData && _repo != null && offer.ok && offer.sdp != null) {
      await _repo!.sendBookingCallSignal(
        callId: callId,
        signalType: 'offer',
        payload: {'sdp': offer.sdp, 'type': offer.type ?? 'offer'},
      );
      _subscribeActiveCall(callId);
    }

    return _activeCall!;
  }

  void _startIncomingCallListener(String profileId) {
    if (_useMockData ||
        _repo == null ||
        profileId.isEmpty ||
        Env.appEnv == 'test') {
      return;
    }
    if (_listeningIncomingProfileId == profileId &&
        _incomingCallPollTimer != null) {
      return;
    }
    _stopIncomingCallListener();
    _listeningIncomingProfileId = profileId;

    _incomingCallChannel = _repo!.subscribeToIncomingCalls(
      profileId: profileId,
      onIncomingCall: (row) => _handleIncomingCallRow(row),
    );

    // Lightweight 2s polling backup so incoming calls ALWAYS ring even if
    // `booking_call_sessions` is not enabled in the Realtime publication.
    _incomingCallPollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) async {
        if (_repo == null || _activeCall != null) return;
        final row = await _repo!.fetchActiveIncomingCall(profileId);
        if (row != null) _handleIncomingCallRow(row);
      },
    );
  }

  void _stopIncomingCallListener() {
    _incomingCallPollTimer?.cancel();
    _incomingCallPollTimer = null;
    _repo?.unsubscribeChannel(_incomingCallChannel);
    _incomingCallChannel = null;
    _listeningIncomingProfileId = null;
  }

  void _handleIncomingCallRow(Map<String, dynamic> row) {
    final callId = (row['id'] ?? '').toString();
    if (callId.isEmpty || _dismissedCallIds.contains(callId)) return;
    final status = BookingCallStatus.fromDb(row['status']?.toString());
    if (status != BookingCallStatus.ringing) return;
    if (_activeCall != null) return;

    final callerId = (row['caller_id'] ?? '').toString();
    final calleeId = (row['callee_id'] ?? '').toString();
    if (callerId == _profile.id) return;

    final bookingId = (row['booking_id'] ?? '').toString();
    final booking = _bookings.where((x) => x.id == bookingId).firstOrNull;
    final pitch = booking != null ? maybePitchById(booking.pitchId) : null;
    final callerRole = (row['caller_role'] ?? 'player').toString();
    final peerName = callerRole == 'player'
        ? (booking?.customer.name ?? 'Player')
        : (pitch?.name ?? 'Pitch Owner');
    final pitchName = pitch?.name ?? 'SIR TL3B Pitch';
    final label = booking != null
        ? '${relDay(booking.date)} · ${booking.time}–${endTime(booking.time, booking.duration)}'
        : 'Booking voice call';

    _activeCall = BookingCallSession(
      id: callId,
      bookingId: bookingId,
      tenantId: (row['tenant_id'] ?? '').toString(),
      callerId: callerId,
      calleeId: calleeId,
      callerRole: callerRole,
      peerName: peerName,
      pitchName: pitchName,
      bookingLabel: label,
      status: BookingCallStatus.ringing,
      isIncoming: true,
      startedAt: DateTime.now(),
    );
    // Hydrate exact booking time & caller/pitch name from Supabase if missing locally.
    if (!_useMockData && _repo != null && bookingId.isNotEmpty) {
      unawaited(() async {
        final meta = await _repo!.fetchBookingMetaForCall(bookingId);
        final cur = _activeCall;
        if (meta == null || cur == null || cur.id != callId) return;
        final freshLabel =
            '${relDay(meta.date)} · ${meta.time}–${endTime(meta.time, meta.duration)}';
        final freshPeer = callerRole == 'player'
            ? meta.playerName
            : meta.pitchName;
        _activeCall = BookingCallSession(
          id: cur.id,
          bookingId: cur.bookingId,
          tenantId: cur.tenantId,
          callerId: cur.callerId,
          calleeId: cur.calleeId,
          callerRole: cur.callerRole,
          peerName: freshPeer,
          pitchName: meta.pitchName,
          bookingLabel: freshLabel,
          status: cur.status,
          isIncoming: cur.isIncoming,
          muted: cur.muted,
          startedAt: cur.startedAt,
          answeredAt: cur.answeredAt,
          connectionState: cur.connectionState,
        );
        notifyListeners();
      }());
    }
    unawaited(
      LocalNotificationService.instance.showIncomingCallNotification(
        callId: callId,
        callerName: peerName,
        pitchName: pitchName,
      ),
    );
    _subscribeActiveCall(callId);
    notifyListeners();
  }

  void _subscribeActiveCall(String callId) {
    if (_repo == null) return;
    _repo!.unsubscribeChannel(_callChannel);
    _activeCallPollTimer?.cancel();
    _callChannel = _repo!.subscribeToCallSignals(
      callId: callId,
      onSignal: (sig) => unawaited(_handleRemoteCallSignal(sig)),
      onSessionUpdate: (row) => _handleCallSessionUpdate(row),
    );
    // Immediate backfill + 1.2s polling backup so caller & callee NEVER miss
    // an SDP offer/answer, ICE candidate, or hangup/accept update.
    unawaited(_pollActiveCallOnce(callId));
    if (Env.appEnv != 'test') {
      _activeCallPollTimer = Timer.periodic(
        const Duration(milliseconds: 1200),
        (_) => unawaited(_pollActiveCallOnce(callId)),
      );
    }
  }

  Future<void> _pollActiveCallOnce(String callId) async {
    final repo = _repo;
    if (repo == null || _activeCall?.id != callId) return;
    final session = await repo.fetchCallSession(callId);
    if (session != null && _activeCall?.id == callId) {
      _handleCallSessionUpdate(session);
    }
    if (_activeCall?.id != callId) return;
    final signals = await repo.fetchCallSignals(callId);
    for (final sig in signals) {
      if (_activeCall?.id != callId) break;
      await _handleRemoteCallSignal(sig);
    }
  }

  void _handleCallSessionUpdate(Map<String, dynamic> row) {
    final call = _activeCall;
    if (call == null) return;
    final nextStatus = BookingCallStatus.fromDb(row['status']?.toString());
    if (nextStatus == call.status && !nextStatus.isTerminal) return;
    _activeCall = call.copyWith(
      status: nextStatus,
      answeredAt: nextStatus == BookingCallStatus.accepted
          ? (call.answeredAt ?? DateTime.now())
          : call.answeredAt,
    );
    if (nextStatus == BookingCallStatus.accepted) {
      unawaited(LocalNotificationService.instance.cancelCallNotification(call.id));
    }
    if (nextStatus.isTerminal) {
      _dismissedCallIds.add(call.id);
      unawaited(LocalNotificationService.instance.cancelCallNotification(call.id));
      _cleanupWebRtc();
      _activeCall = null;
      if (nextStatus == BookingCallStatus.cancelledByBooking) {
        toast('Call ended because booking was cancelled or refused', ToastTone.info);
      } else if (nextStatus == BookingCallStatus.rejected) {
        toast('Call declined', ToastTone.info);
      }
    }
    notifyListeners();
  }

  Future<void> _handleRemoteCallSignal(Map<String, dynamic> sig) async {
    final call = _activeCall;
    if (call == null) return;
    final sender = sig['sender_id']?.toString();
    if (sender == _profile.id) return;

    final sigId = (sig['id'] ?? '').toString();
    if (sigId.isNotEmpty && !_processedSignalIds.add(sigId)) return;

    final type = sig['signal_type']?.toString();
    final payload = sig['payload'] is Map
        ? Map<String, dynamic>.from(sig['payload'] as Map)
        : const <String, dynamic>{};

    if (type == 'offer' && payload['sdp'] != null) {
      // Only answer once the callee has accepted and initialized WebRTC.
      if (!call.isIncoming ||
          call.status != BookingCallStatus.accepted ||
          _webrtc == null) {
        if (sigId.isNotEmpty) _processedSignalIds.remove(sigId);
        return;
      }
      if (_remoteDescriptionSet || _answeringOffer) return;
      _answeringOffer = true;
      try {
        final ans = await _webrtc!.acceptOfferAndCreateAnswer(
          sdp: payload['sdp'].toString(),
          type: payload['type']?.toString() ?? 'offer',
        );
        if (ans.ok && ans.sdp != null && _repo != null) {
          _remoteDescriptionSet = true;
          await _repo!.sendBookingCallSignal(
            callId: call.id,
            signalType: 'answer',
            payload: {'sdp': ans.sdp, 'type': ans.type ?? 'answer'},
          );
          await _drainPendingRemoteCandidates();
        }
      } finally {
        _answeringOffer = false;
      }
    } else if (type == 'answer' && payload['sdp'] != null) {
      if (call.isIncoming || _webrtc == null || _remoteDescriptionSet) return;
      final ok = await _webrtc!.setRemoteAnswer(
        sdp: payload['sdp'].toString(),
        type: payload['type']?.toString() ?? 'answer',
      );
      if (ok) {
        _remoteDescriptionSet = true;
        await _drainPendingRemoteCandidates();
      }
    } else if (type == 'ice_candidate' && payload.isNotEmpty) {
      if (_webrtc == null || !_remoteDescriptionSet) {
        _pendingRemoteCandidates.add(payload);
      } else {
        await _webrtc!.addIceCandidate(payload);
      }
    }
  }

  Future<void> _drainPendingRemoteCandidates() async {
    if (_webrtc == null || _pendingRemoteCandidates.isEmpty) return;
    final copy = List<Map<String, dynamic>>.from(_pendingRemoteCandidates);
    _pendingRemoteCandidates.clear();
    for (final c in copy) {
      await _webrtc?.addIceCandidate(c);
    }
  }

  Future<void> acceptIncomingCall() async {
    final call = _activeCall;
    if (call == null || call.status != BookingCallStatus.ringing) return;

    // Stop ringtone and dismiss incoming-call notification BEFORE configuring
    // WebRTC's iOS/Android voice-chat audio session so audio is never muted.
    await LocalNotificationService.instance.cancelCallNotification(call.id);

    if (!_useMockData && _repo != null) {
      _webrtc?.hangup();
      _webrtc = createWebRtcAudioEngine();
      // Reset BOTH processed IDs and pending candidates so `_subscribeActiveCall`
      // cleanly replays the caller's SDP offer AND every ICE candidate sent while ringing!
      _processedSignalIds.clear();
      _pendingRemoteCandidates.clear();
      _remoteDescriptionSet = false;
      _answeringOffer = false;

      final initRes = await _webrtc!.initialize(
        iceServers: Env.webrtcIceServers,
        onIceCandidate: (cand) {
          if (_repo != null && _activeCall != null) {
            unawaited(
              _repo!
                  .sendBookingCallSignal(
                    callId: _activeCall!.id,
                    signalType: 'ice_candidate',
                    payload: cand,
                  )
                  .catchError((_) {}),
            );
          }
        },
        onConnectionState: (state) {
          if (_activeCall != null) {
            _activeCall = _activeCall!.copyWith(connectionState: state);
            notifyListeners();
          }
        },
      );

      if (!initRes.ok) {
        toast(
          initRes.error ?? 'Microphone access is required to answer calls.',
          ToastTone.error,
        );
        await rejectIncomingCall();
        return;
      }

      await _repo!.respondBookingCall(callId: call.id, action: 'accept');
    }

    _activeCall = call.copyWith(
      status: BookingCallStatus.accepted,
      answeredAt: DateTime.now(),
    );
    notifyListeners();

    if (!_useMockData && _repo != null) {
      _subscribeActiveCall(call.id);
    }
  }

  Future<void> rejectIncomingCall() async {
    final call = _activeCall;
    if (call == null) return;
    _dismissedCallIds.add(call.id);
    unawaited(LocalNotificationService.instance.cancelCallNotification(call.id));
    if (!_useMockData && _repo != null) {
      unawaited(
        _repo!
            .respondBookingCall(callId: call.id, action: 'reject')
            .catchError((_) => const <String, dynamic>{}),
      );
    }
    _cleanupWebRtc();
    _activeCall = null;
    notifyListeners();
  }

  Future<void> endActiveCall() async {
    final call = _activeCall;
    if (call == null) return;
    _dismissedCallIds.add(call.id);
    unawaited(LocalNotificationService.instance.cancelCallNotification(call.id));
    if (!_useMockData && _repo != null) {
      unawaited(
        _repo!
            .respondBookingCall(callId: call.id, action: 'end')
            .catchError((_) => const <String, dynamic>{}),
      );
    }
    _cleanupWebRtc();
    _activeCall = null;
    notifyListeners();
  }

  void toggleCallMute() {
    final call = _activeCall;
    if (call == null) return;
    final nextMuted = !call.muted;
    _webrtc?.setMuted(nextMuted);
    _activeCall = call.copyWith(muted: nextMuted);
    notifyListeners();
  }

  Future<void> setCallSpeaker(bool enabled) async {
    await _webrtc?.setSpeakerphone(enabled);
  }

  /// Terminates any active/ringing call tied to a booking when that booking
  /// is refused, cancelled, or expired.
  void terminateCallsForBooking(String bookingId) {
    if (_activeCall != null && _activeCall!.bookingId == bookingId) {
      _dismissedCallIds.add(_activeCall!.id);
      unawaited(
        LocalNotificationService.instance.cancelCallNotification(_activeCall!.id),
      );
      _cleanupWebRtc();
      _activeCall = null;
      toast('Call ended · booking is no longer active', ToastTone.info);
      notifyListeners();
    }
  }

  void _cleanupWebRtc() {
    unawaited(AppSoundService.instance.stopCallRingtone());
    _activeCallPollTimer?.cancel();
    _activeCallPollTimer = null;
    _repo?.unsubscribeChannel(_callChannel);
    _callChannel = null;
    _processedSignalIds.clear();
    _pendingRemoteCandidates.clear();
    _remoteDescriptionSet = false;
    _answeringOffer = false;
    _webrtc?.hangup();
    _webrtc = null;
  }

  @override
  void dispose() {
    _stopLiveSyncTimer();
    _stopIncomingCallListener();
    _cleanupWebRtc();
    super.dispose();
  }

  void setPlan(PlanId id, BillingCycle billing) {
    _plan = PlanSelection(id: id, billing: billing);
    _tenants = _tenants
        .map((t) => t.id == _activeTenantId ? t.copyWith(plan: id) : t)
        .toList();
    final title = id.key[0].toUpperCase() + id.key.substring(1);
    _log('owner', '${_business.name} switched to the $title plan (${billing.name})');
    notifyListeners();
    if (!_useMockData && _repo != null && _activeTenantId.isNotEmpty) {
      unawaited(
        _repo!
            .updateTenantSubscriptionPlan(
              tenantId: _activeTenantId,
              planId: id,
              billing: billing,
            )
            .catchError((e) => toast('Plan sync error: $e', ToastTone.error)),
      );
    }
  }

  void switchWorkspace(String tenantId) {
    final target = _tenants.where((t) => t.id == tenantId).firstOrNull;
    if (target == null || target.id == _activeTenantId) return;
    _activeTenantId = target.id;
    _plan = PlanSelection(id: target.plan, billing: _plan.billing);
    _business = _business.copyWith(
      name: target.name,
      city: target.city,
      email: target.email,
    );
    toast('Switched workspace to ${target.name}', ToastTone.info);
    notifyListeners();
    if (!_useMockData && _repo != null) {
      unawaited(loadFromSupabase(_repo!));
    }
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
        (b.status != BookingStatus.confirmed &&
            b.status != BookingStatus.pending) ||
        b.source != BookingSource.app) {
      return null;
    }
    final existing = _passes[bookingId];
    if (existing != null && existing.isActive) {
      // In live mode, never surface a stale local-only synthetic pass.
      if (!_useMockData && !_serverSyncedPassIds.contains(bookingId)) {
        return null;
      }
      return existing;
    }
    return null;
  }

  bool isPassLoading(String bookingId) => _loadingPassIds.contains(bookingId);

  /// Ensures a real server-backed arrival QR & PIN pass is loaded for a booking
  /// (`get_my_booking_qr` in live mode; deterministic local pass in mock/test mode).
  Future<BookingVerificationPass?> loadPassForBooking(
    String bookingId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final existing = passForBooking(bookingId);
      if (existing != null) return existing;
    }

    final b = _bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null ||
        (b.status != BookingStatus.confirmed &&
            b.status != BookingStatus.pending) ||
        b.source != BookingSource.app) {
      return null;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final p = pitchById(b.pitchId);

    if (!_useMockData && _repo != null) {
      if (_loadingPassIds.contains(bookingId)) return passForBooking(bookingId);
      _loadingPassIds.add(bookingId);
      notifyListeners();
      try {
        final qr = await _repo!.getMyBookingQr(bookingId);
        final token = qr['qr_token']?.toString() ?? '';
        final pin = qr['pin']?.toString() ?? '';
        if (token.isNotEmpty && pin.isNotEmpty) {
          final pass = BookingVerificationPass(
            credentialId: (qr['credential_id'] ?? bookingId).toString(),
            bookingId: bookingId,
            tenantId: p.tenantId,
            qrToken: token,
            pin: pin,
            expiresAt: DateTime.tryParse(qr['expires_at']?.toString() ?? '')
                    ?.millisecondsSinceEpoch ??
                (now + 7 * 86400000),
          );
          _passes = {..._passes, bookingId: pass};
          _serverSyncedPassIds.add(bookingId);
          return pass;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SIRTL3B QR] getMyBookingQr($bookingId) failed: $e');
        }
      } finally {
        _loadingPassIds.remove(bookingId);
        notifyListeners();
      }
      // Never invent a fake un-persisted pass in live mode — wait for real DB credential.
      return null;
    }

    final issued = _issuePassInternal(b, now);
    notifyListeners();
    return issued;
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

    if (!_useMockData && _repo != null) {
      unawaited(() async {
        try {
          final qr = await _repo!.rotateBookingVerification(
            bookingId,
            reason: reason ?? 'player_rotated',
          );
          final token = qr['qr_token']?.toString() ?? '';
          final pin = qr['pin']?.toString() ?? '';
          if (token.isNotEmpty && pin.isNotEmpty) {
            final p = pitchById(b.pitchId);
            final fresh = BookingVerificationPass(
              credentialId: (qr['credential_id'] ?? bookingId).toString(),
              bookingId: bookingId,
              tenantId: p.tenantId,
              qrToken: token,
              pin: pin,
              expiresAt: DateTime.tryParse(qr['expires_at']?.toString() ?? '')
                      ?.millisecondsSinceEpoch ??
                  (DateTime.now().millisecondsSinceEpoch + 7 * 86400000),
              rotationCount: nextCount,
            );
            _passes = {..._passes, bookingId: fresh};
            _serverSyncedPassIds.add(bookingId);
            toast('New QR & PIN issued · previous pass revoked');
            notifyListeners();
          }
        } catch (e) {
          toast('Could not rotate pass: $e', ToastTone.error);
        }
      }());
      return current;
    }

    final fresh = _issuePassInternal(b, now, rotationCount: nextCount);
    final p = pitchById(b.pitchId);
    if (actor != Role.player && b.customer.id == _profile.id) {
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

  /// Live-aware arrival check-in: supports QR-only, PIN-only, or QR + PIN
  /// verification against Supabase `verify_booking_qr_pin` RPC when connected,
  /// or local deterministic verification in mock/test mode.
  Future<QrPinVerifyOutcome> verifyBookingQrPinLive({
    String qrToken = '',
    String pin = '',
    String? bookingId,
    required Role actor,
  }) async {
    if (_useMockData || _repo == null) {
      return verifyBookingQrPin(
        qrToken: qrToken,
        pin: pin,
        bookingId: bookingId,
        actor: actor,
      );
    }
    final trimmedQr = qrToken.trim();
    final trimmedPin = pin.trim();
    final hasQr = trimmedQr.isNotEmpty;
    final hasPin = trimmedPin.length >= 4;
    if (!hasQr && !hasPin) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.verificationFailed,
        message: 'Scan/paste the player’s QR code OR enter their 4-digit PIN.',
      );
    }

    try {
      final res = await _repo!.verifyBookingQrPin(
        qrToken: hasQr ? trimmedQr : null,
        pin: hasPin ? trimmedPin : null,
        bookingId: bookingId,
        tenantId: _activeTenantId.isEmpty ? null : _activeTenantId,
      );
      final ok = res['is_verified'] == true ||
          (res['result']?.toString() == 'success');
      final verifiedBookingId = (res['booking_id'] ?? bookingId ?? '').toString();
      final resultCode = res['result']?.toString() ?? '';
      final defaultErr = switch (resultCode) {
        'already_used' => 'This arrival pass has already been used for check-in.',
        'locked' => 'Locked after too many wrong PIN attempts. Wait 10 min or use QR.',
        'expired' => 'This arrival pass has expired.',
        'invalid_state' => 'Only confirmed bookings can be checked in.',
        'outside_window' => 'Check-in window is not open yet.',
        _ => 'Invalid QR code or PIN. Please check and try again.',
      };
      final msg = (res['message'] ??
              (ok
                  ? (hasQr && hasPin
                      ? 'Arrival verified via QR + PIN · checked in!'
                      : hasQr
                          ? 'Arrival verified via QR · checked in!'
                          : 'Arrival verified via PIN · checked in!')
                  : defaultErr))
          .toString();

      if (ok) {
        await retrySync();
        final matchedBooking = _bookings
            .where((x) => x.id == verifiedBookingId)
            .firstOrNull;
        final matchedPitch = matchedBooking != null
            ? maybePitchById(matchedBooking.pitchId)
            : null;
        if (matchedBooking != null &&
            matchedBooking.customer.id.contains('-')) {
          unawaited(
            _repo!.triggerRemotePush(
              recipientUserId: matchedBooking.customer.id,
              title: 'Checked in at ${matchedPitch?.name ?? 'the venue'}',
              body:
                  'Your arrival was verified via QR/PIN. Enjoy your match!',
              type: 'booking_checked_in',
              bookingId: matchedBooking.id,
            ),
          );
        }
        toast('Arrival verified · player checked in');
        return QrPinVerifyOutcome(
          isVerified: true,
          result: VerificationAttemptResult.success,
          message: msg,
          booking: matchedBooking,
          pitch: matchedPitch,
        );
      }

      return QrPinVerifyOutcome(
        isVerified: false,
        result: switch (resultCode) {
          'already_used' => VerificationAttemptResult.alreadyUsed,
          'locked' => VerificationAttemptResult.locked,
          'expired' => VerificationAttemptResult.expired,
          'invalid_state' => VerificationAttemptResult.invalidState,
          'outside_window' => VerificationAttemptResult.outsideWindow,
          _ => VerificationAttemptResult.verificationFailed,
        },
        message: msg,
        attemptsLeft: (res['attempts_left'] as num?)?.toInt(),
      );
    } catch (e) {
      return QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.verificationFailed,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  QrPinVerifyOutcome verifyBookingQrPin({
    String qrToken = '',
    String pin = '',
    String? bookingId,
    required Role actor,
  }) {
    final trimmedQr = qrToken.trim();
    final trimmedPin = pin.trim();
    final hasQr = trimmedQr.isNotEmpty;
    final hasPin = trimmedPin.isNotEmpty;
    final now = DateTime.now().millisecondsSinceEpoch;

    if (!hasQr && !hasPin) {
      return const QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.verificationFailed,
        message: 'Scan a QR code OR enter the player’s 4-digit PIN.',
      );
    }

    BookingVerificationPass? matched;
    if (hasQr) {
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
          message:
              'Invalid or rotated QR pass. Ask the player to refresh their pass.',
        );
      }
    } else if (bookingId != null && bookingId.isNotEmpty) {
      matched = _passes[bookingId];
      if (matched == null) {
        return const QrPinVerifyOutcome(
          isVerified: false,
          result: VerificationAttemptResult.verificationFailed,
          message: 'No active check-in pass found for this booking.',
        );
      }
    } else {
      // PIN-only lookup across active confirmed bookings in this workspace.
      for (final pass in _passes.values) {
        if (pass.tenantId != _activeTenantId) continue;
        if (pass.revokedAt != null || pass.usedAt != null) continue;
        final bk = _bookings.where((x) => x.id == pass.bookingId).firstOrNull;
        if (bk == null || bk.status != BookingStatus.confirmed) continue;
        if (pass.pin == trimmedPin) {
          matched = pass;
          break;
        }
      }
      if (matched == null) {
        return const QrPinVerifyOutcome(
          isVerified: false,
          result: VerificationAttemptResult.verificationFailed,
          message:
              'No confirmed booking in this workspace matches that 4-digit PIN.',
        );
      }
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
        message:
            'This QR pass was revoked. Ask the player for their latest pass.',
      );
    }

    if (b.status != BookingStatus.confirmed) {
      return QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.invalidState,
        message:
            'Only confirmed bookings can be checked in (current: ${b.status.key}).',
      );
    }

    if (matched.isLocked(now)) {
      return QrPinVerifyOutcome(
        isVerified: false,
        result: VerificationAttemptResult.locked,
        message:
            'Pass locked after ${Env.verificationMaxPinAttempts} wrong PIN attempts. Use manual check-in after ID verification or wait 10 min.',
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

    // Validate PIN whenever PIN was supplied (or required because QR was omitted).
    // If only QR was supplied, valid QR alone is sufficient to check in!
    final maxAttempts = Env.verificationMaxPinAttempts;
    if (hasPin && trimmedPin != matched.pin) {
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

    final viaLabel = hasQr && hasPin
        ? 'QR + PIN'
        : hasQr
            ? 'QR code'
            : 'PIN';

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
          TimelineEntry(label: 'Verified arrival via $viaLabel', at: now),
        ],
      );
      return checkedInBooking!;
    }).toList();

    if (b.customer.id == _profile.id) {
      _notify(
        audience: NoticeAudience.player,
        type: NoticeType.checkin,
        title: '$viaLabel check-in verified',
        body: 'Checked in at ${p.name} (${b.time}). Have a great game!',
        bookingId: b.id,
      );
    }
    _log(
      actor.name,
      '${actor == Role.staff ? (_useMockData ? 'Reda (staff)' : '${_profile.name} (staff)') : _business.name} verified $viaLabel for ${b.customer.name} · ${p.name}',
    );
    toast('Verified ${b.customer.name} via $viaLabel');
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
    if (!_useMockData && _repo != null) {
      final repo = _repo!;
      unawaited(() async {
        try {
          await repo.openAttendanceDispute(
            bookingId: b.id,
            reason: cleanReason,
          );
        } catch (e) {
          toast('Dispute sync error: $e', ToastTone.error);
        }
      }());
    }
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
            ? (_useMockData ? 'Salma (Manager)' : '${_profile.name} (Staff)')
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

    if (target.playerId == _profile.id) {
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
    if (!_useMockData && _repo != null) {
      final dbDecision =
          decision == DisputeStatus.accepted ? 'accepted' : 'rejected';
      unawaited(
        _repo!.resolveAttendanceDispute(
          disputeId: disputeId,
          decision: dbDecision,
          note: cleanNote,
        ),
      );
    }
  }

  PlayerReliability reliabilityForPlayer({
    String? playerId,
    String? playerName,
  }) {
    final targetId = playerId ?? _profile.id;
    final targetName = playerName ?? _profile.name;
    if (!_useMockData &&
        _serverReliability != null &&
        (playerId == null || playerId == _profile.id)) {
      return _serverReliability!;
    }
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
