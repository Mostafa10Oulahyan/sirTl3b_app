import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/auth/clerk_auth_service.dart';
import '../../core/i18n/app_l10n.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';
import '../venue/venue_widgets.dart';

class StaffApp extends StatelessWidget {
  const StaffApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    if (!s.canAccessRole(Role.staff)) {
      return ColoredBox(
        color: AppColors.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmptyState(
                  icon: LucideIcons.lock,
                  title: 'Staff access required',
                  body:
                      'You need an active staff membership in a venue workspace to access this view.',
                ),
                const SizedBox(height: 16),
                PgButton(
                  onPressed: () => s.setRole(Role.player),
                  child: const Text('Return to Player'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return const _StaffMain();
  }
}

StaffMember _resolveCurrentStaff(AppStore s) {
  final ws = s.activeWorkspace;
  final myId = s.profile.id;
  final myMemberId = ws?.memberId ?? '';
  final myEmail = s.profile.email.trim().toLowerCase();
  final existing = s.staff
      .where(
        (x) =>
            (myId.isNotEmpty && x.userId == myId) ||
            (myMemberId.isNotEmpty && x.id == myMemberId) ||
            (myEmail.isNotEmpty && x.email.trim().toLowerCase() == myEmail),
      )
      .firstOrNull;
  if (existing != null) {
    final liveName = s.profile.name.trim();
    return existing.copyWith(
      name: liveName.isNotEmpty ? liveName : existing.name,
      avatarUrl: s.profile.avatarUrl ?? existing.avatarUrl,
    );
  }
  return StaffMember(
    id: ws?.memberId ?? s.profile.id,
    userId: s.profile.id.isNotEmpty ? s.profile.id : null,
    name: s.profile.name,
    email: s.profile.email,
    avatarUrl: s.profile.avatarUrl,
    role: ws?.role == 'manager' || ws?.role == 'owner'
        ? StaffRole.manager
        : ws?.role == 'receptionist'
            ? StaffRole.receptionist
            : StaffRole.groundskeeper,
    status: StaffStatus.active,
    permissions: {
      PermKey.bookings: s.hasTenantPermission('view_bookings'),
      PermKey.requests: s.hasTenantPermission('manage_bookings'),
      PermKey.checkin: s.hasTenantPermission('record_attendance'),
      PermKey.walkins: s.hasTenantPermission('create_walkin_bookings'),
      PermKey.revenue: s.hasTenantPermission('view_reports') ||
          s.hasTenantPermission('manage_payments'),
      PermKey.settings: s.hasTenantPermission('manage_settings'),
    },
  );
}

enum _StaffTab { today, requests, walkin, activity }

class _StaffMain extends StatefulWidget {
  const _StaffMain();

  @override
  State<_StaffMain> createState() => _StaffMainState();
}

class _StaffMainState extends State<_StaffMain> {
  _StaffTab _tab = _StaffTab.today;
  late final NavStack _nav;

  @override
  void initState() {
    super.initState();
    _nav = NavStack(const NavRoute('root'));
    _nav.addListener(_onNav);
  }

  void _onNav() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nav.removeListener(_onNav);
    _nav.dispose();
    super.dispose();
  }

  void _setTab(_StaffTab t) {
    setState(() => _tab = t);
    _nav.reset('root');
  }

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final me = _resolveCurrentStaff(s);

    final r = s.navRequest;
    if (r != null && r.role == Role.staff && !handledNav.contains(r.n)) {
      handledNav.add(r.n);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final t in _StaffTab.values) {
          if (t.name == r.target) {
            _setTab(t);
            break;
          }
        }
      });
    }

    if (me.status != StaffStatus.active) {
      return ColoredBox(
        color: AppColors.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.bad.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    LucideIcons.ban,
                    size: 28,
                    color: AppColors.bad,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Access paused',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.fg,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your account was deactivated by the venue owner. Contact your manager to restore access.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                PgButton(
                  variant: PgButtonVariant.secondary,
                  onPressed: () async {
                    final clerkAuth = context.read<ClerkAuthService>();
                    await clerkAuth.signOut();
                    s.setFlag(staffAuthed: false, playerAuthed: false);
                  },
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final perms = me.permissions;
    final pending = v.venueBookings
        .where((b) => b.status == BookingStatus.pending)
        .length;
    final top = _nav.top;
    void openBooking(String id) => _nav.push('booking', {'id': id});

    Widget content;
    if (top.name == 'booking') {
      content = VenueBookingDetails(
        key: ValueKey('${_nav.depth}-booking'),
        id: top.params['id'] as String,
        actor: Role.staff,
        onBack: _nav.pop,
        canAccept: perms[PermKey.requests] ?? false,
        showRevenue: perms[PermKey.revenue] ?? false,
      );
    } else if (top.name == 'customers') {
      content = CustomersScreen(
        key: ValueKey('${_nav.depth}-customers'),
        onBack: _nav.pop,
        onOpenBooking: openBooking,
        showRevenue: perms[PermKey.revenue] ?? false,
      );
    } else {
      final body = switch (_tab) {
        _StaffTab.today => _TodayTab(
            open: openBooking,
            canCheckIn: perms[PermKey.checkin] ?? false,
          ),
        _StaffTab.requests => _StaffRequestsTab(
            open: openBooking,
            canAccept: perms[PermKey.requests] ?? false,
          ),
        _StaffTab.walkin => (perms[PermKey.walkins] ?? false)
            ? WalkInForm(
                actor: Role.staff,
                canEditPrice: false,
                onOpenBooking: openBooking,
              )
            : const _LockedTab(
                title: 'Walk-ins disabled',
                body:
                    'Your role can’t register walk-ins. Ask the owner to grant this permission.',
              ),
        _StaffTab.activity => _StaffActivityTab(
            openCustomers: () => _nav.push('customers'),
          ),
      };

      final l10n = AppL10n.of(context);
      content = Column(
        children: [
          Expanded(child: body),
          PgTabBar<_StaffTab>(
            value: _tab,
            onChanged: _setTab,
            items: [
              PgTabItem(
                value: _StaffTab.today,
                label: l10n('nav.today'),
                icon: LucideIcons.calendarDays,
              ),
              PgTabItem(
                value: _StaffTab.requests,
                label: l10n('nav.requests'),
                icon: LucideIcons.inbox,
                badge: pending,
              ),
              PgTabItem(
                value: _StaffTab.walkin,
                label: l10n('nav.walkin'),
                icon: LucideIcons.userPlus,
              ),
              PgTabItem(
                value: _StaffTab.activity,
                label: l10n('nav.activity'),
                icon: LucideIcons.clipboardList,
              ),
            ],
          ),
        ],
      );
    }

    return PopScope(
      canPop: _nav.depth <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _nav.pop();
      },
      child: content,
    );
  }
}

class _LockedTab extends StatelessWidget {
  const _LockedTab({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Screen(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 96),
          child: EmptyState(icon: LucideIcons.lock, title: title, body: body),
        ),
      ],
    );
  }
}

class _TodayTab extends StatelessWidget {
  const _TodayTab({required this.open, required this.canCheckIn});
  final ValueChanged<String> open;
  final bool canCheckIn;

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final me = _resolveCurrentStaff(s);

    final today = v.venueBookings
        .where((b) =>
            b.date == dayKey(0) &&
            b.status != BookingStatus.cancelled &&
            b.status != BookingStatus.rejected)
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));

    final tomorrow = v.venueBookings
        .where((b) =>
            b.date == dayKey(1) &&
            (b.status == BookingStatus.confirmed ||
                b.status == BookingStatus.pending))
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));

    Booking? next;
    for (final b in today) {
      if (b.status == BookingStatus.confirmed) {
        next = b;
        break;
      }
    }

    final stats = [
      (
        'Bookings',
        today.where((b) => b.status != BookingStatus.pending).length,
      ),
      (
        'Checked in',
        today
            .where((b) =>
                b.status == BookingStatus.checkedIn ||
                b.status == BookingStatus.completed)
            .length,
      ),
      ('Expected', today.where((b) => b.status == BookingStatus.confirmed).length),
      ('No-shows', today.where((b) => b.status == BookingStatus.noShow).length),
    ];

    return Screen(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Avatar(
                name: me.name,
                size: 42,
                imageUrl: me.avatarUrl ?? s.profile.avatarUrl,
                imageBytes: s.localAvatarBytes,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    Text(
                      '${me.role.label} · ${s.activeTenant.name}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              PgIconButton(
                icon: LucideIcons.arrowLeftRight,
                label: 'Switch workspace',
                onPressed: () => showWorkspaceSwitcherSheet(context),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lime.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.lime.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'On shift',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.lime,
                  ),
                ),
                Expanded(
                  child: Text(
                    ' · 16:00 – 00:00 · ${fmtDate(dayKey(0))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const PageTitle(title: 'Today’s schedule'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              for (int i = 0; i < stats.length; i++) ...[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${stats[i].$2}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                        Text(
                          stats[i].$1,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < stats.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        if (canCheckIn)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: PgButton(
              full: true,
              size: PgButtonSize.lg,
              icon: LucideIcons.scanLine,
              onPressed: () => showQrPinScannerSheet(
                context: context,
                actor: Role.staff,
                onVerifiedBooking: open,
              ),
              child: const Text('Scan Player Arrival QR + PIN'),
            ),
          ),
        if (next != null)
          Section(
            title: 'Next arrival',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.lime.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => open(next!.id),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lime,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  next.time,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    height: 1,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${next.duration} MIN',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  next.customer.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Text(
                                  '${s.pitchById(next.pitchId).name} · until ${endTime(next.time, next.duration)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                                Text(
                                  'Collect ${next.price} DH cash',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.warn,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            LucideIcons.chevronRight,
                            size: 18,
                            color: AppColors.muted,
                          ),
                        ],
                      ),
                    ),
                    if (canCheckIn) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          PgButton(
                            variant: PgButtonVariant.secondary,
                            icon: LucideIcons.x,
                            onPressed: () {
                              final targetId = next!.id;
                              showPgDialog(
                                context: context,
                                title: 'Mark as no-show?',
                                body:
                                    'The owner and player will see this on the booking.',
                                confirmLabel: 'Mark no-show',
                                tone: PgButtonVariant.danger,
                                onConfirm: () {
                                  s.setStatus(
                                    targetId,
                                    BookingStatus.noShow,
                                    Role.staff,
                                  );
                                  s.toast('Marked as no-show', ToastTone.info);
                                },
                              );
                            },
                            child: const Text('No-show'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: PgButton(
                              full: true,
                              icon: next.source == BookingSource.app
                                  ? LucideIcons.scanLine
                                  : LucideIcons.userCheck,
                              onPressed: () {
                                if (next!.source == BookingSource.app) {
                                  showQrPinScannerSheet(
                                    context: context,
                                    actor: Role.staff,
                                    preselectedBookingId: next.id,
                                    onVerifiedBooking: open,
                                  );
                                } else {
                                  s.setStatus(
                                    next.id,
                                    BookingStatus.checkedIn,
                                    Role.staff,
                                  );
                                  s.toast('${next.customer.name} checked in');
                                }
                              },
                              child: Text(
                                next.source == BookingSource.app
                                    ? 'Verify QR + PIN'
                                    : 'Check in',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        Section(
          title: 'All bookings today',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: today.isNotEmpty
                ? PgCard(
                    clip: true,
                    child: Column(
                      children: [
                        for (int i = 0; i < today.length; i++)
                          VenueBookingRow(
                            b: today[i],
                            showPrice: false,
                            isLast: i == today.length - 1,
                            onOpen: () => open(today[i].id),
                          ),
                      ],
                    ),
                  )
                : const EmptyState(
                    icon: LucideIcons.calendarDays,
                    title: 'Quiet day',
                    body: 'No bookings scheduled today.',
                  ),
          ),
        ),
        Section(
          title: 'Tomorrow',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: tomorrow.isNotEmpty
                ? PgCard(
                    clip: true,
                    child: Column(
                      children: [
                        for (int i = 0; i < tomorrow.length; i++)
                          VenueBookingRow(
                            b: tomorrow[i],
                            showPrice: false,
                            isLast: i == tomorrow.length - 1,
                            onOpen: () => open(tomorrow[i].id),
                          ),
                      ],
                    ),
                  )
                : const PgCard(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Nothing yet for tomorrow.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: AppColors.muted),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _StaffRequestsTab extends StatelessWidget {
  const _StaffRequestsTab({required this.open, required this.canAccept});
  final ValueChanged<String> open;
  final bool canAccept;

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final list = v.venueBookings
        .where((b) => b.status == BookingStatus.pending)
        .toList()
      ..sort((a, b) => '${a.date}${a.time}'.compareTo('${b.date}${b.time}'));

    return Screen(
      children: [
        const PageTitle(eyebrow: 'Needs confirmation', title: 'New requests'),
        if (!canAccept)
          Container(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: const Row(
              children: [
                Icon(LucideIcons.lock, size: 16, color: AppColors.muted),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'View only — your role can’t accept requests.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: list.isNotEmpty
              ? Column(
                  children: [
                    for (int i = 0; i < list.length; i++) ...[
                      PgCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            InkWell(
                              onTap: () => open(list[i].id),
                              child: Row(
                                children: [
                                  Avatar(
                                    name: list[i].customer.name,
                                    size: 42,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          list[i].customer.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 15,
                                            color: AppColors.fg,
                                          ),
                                        ),
                                        Text(
                                          '${s.pitchById(list[i].pitchId).name} · ${relDay(list[i].date)} ${list[i].time} · ${list[i].duration}m',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const StatusBadge(status: 'pending'),
                                ],
                              ),
                            ),
                            if (canAccept) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: PgButton(
                                      full: true,
                                      variant: PgButtonVariant.secondary,
                                      icon: LucideIcons.x,
                                      onPressed: () {
                                        s.setStatus(
                                          list[i].id,
                                          BookingStatus.rejected,
                                          Role.staff,
                                        );
                                        s.toast(
                                          'Request declined',
                                          ToastTone.info,
                                        );
                                      },
                                      child: const Text('Decline'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: PgButton(
                                      full: true,
                                      icon: LucideIcons.circleCheck,
                                      onPressed: () {
                                        s.setStatus(
                                          list[i].id,
                                          BookingStatus.confirmed,
                                          Role.staff,
                                        );
                                        s.toast('Booking confirmed');
                                      },
                                      child: const Text('Confirm'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (i < list.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                )
              : const EmptyState(
                  icon: LucideIcons.inbox,
                  title: 'No pending requests',
                  body: 'New app bookings will appear here.',
                ),
        ),
      ],
    );
  }
}

class _StaffActivityTab extends StatelessWidget {
  const _StaffActivityTab({required this.openCustomers});
  final VoidCallback openCustomers;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final now = DateTime.now().millisecondsSinceEpoch;
    final today = s.activity
        .where((a) => a.role != 'admin' && now - a.at < 86400000)
        .toList();

    return Screen(
      children: [
        const PageTitle(eyebrow: 'Your venue', title: 'Daily activity'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: PgCard(
            onTap: openCustomers,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.forest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    LucideIcons.users,
                    size: 19,
                    color: AppColors.lime,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Customer information',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.fg,
                        ),
                      ),
                      Text(
                        'Contacts and visit history',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
        Section(
          title: 'Today',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: PgCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (int i = 0; i < today.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: i < today.length - 1
                          ? const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: AppColors.line),
                              ),
                            )
                          : null,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              LucideIcons.clock,
                              size: 15,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  today[i].text,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.35,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Text(
                                  timeAgo(today[i].at),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Section(
          title: 'Owner-only areas',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: PgCard(
              clip: true,
              child: Column(
                children: [
                  for (final item in const [
                    'Revenue & analytics',
                    'Subscription & billing',
                    'Pricing & business settings',
                  ])
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: item != 'Pricing & business settings'
                          ? const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: AppColors.line),
                              ),
                            )
                          : null,
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.lock,
                            size: 16,
                            color: AppColors.muted,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
