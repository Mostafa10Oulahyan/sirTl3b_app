import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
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
    final authed = context.select<AppStore, bool>((s) => s.flags.staffAuthed);
    return authed ? const _StaffMain() : const _StaffLogin();
  }
}

class _StaffLogin extends StatefulWidget {
  const _StaffLogin();

  @override
  State<_StaffLogin> createState() => _StaffLoginState();
}

class _StaffLoginState extends State<_StaffLogin> {
  String _pin = '';
  bool _err = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _press(String k, StaffMember me, AppStore s) {
    setState(() => _err = false);
    if (k == 'del') {
      if (_pin.isNotEmpty) {
        setState(() => _pin = _pin.substring(0, _pin.length - 1));
      }
      return;
    }
    if (_pin.length >= 4) return;
    final next = '$_pin$k';
    setState(() => _pin = next);
    if (next.length == 4) {
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 250), () {
        if (!mounted) return;
        if (next == '2580') {
          s.setFlag(staffAuthed: true);
          s.toast('Shift started · welcome ${me.name.split(' ').first}');
        } else {
          setState(() {
            _err = true;
            _pin = '';
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final me = s.staff.firstWhere((x) => x.id == 's2');
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', 'del'];

    return ColoredBox(
      color: AppColors.ink,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Logo(size: 24),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'STAFF',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            Avatar(name: me.name, size: 72),
            const SizedBox(height: 16),
            const Text(
              'ATLAS SPORTS GROUP',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.68,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Hi, ${me.name.split(' ').first}',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: AppColors.fg,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${me.phone} · ',
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                GestureDetector(
                  onTap: () => s.toast(
                    'Ask your manager to switch accounts',
                    ToastTone.info,
                  ),
                  child: const Text(
                    'Not you?',
                    style: TextStyle(fontSize: 14, color: AppColors.lime),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 0; i < 4; i++)
                  Container(
                    margin: EdgeInsets.only(right: i < 3 ? 16 : 0),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _err
                          ? AppColors.bad
                          : i < _pin.length
                              ? AppColors.lime
                              : Colors.transparent,
                      border: Border.all(
                        width: 2,
                        color: _err
                            ? AppColors.bad
                            : i < _pin.length
                                ? AppColors.lime
                                : Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _err
                  ? 'Incorrect PIN, try again'
                  : 'Enter your 4-digit PIN · demo 2580',
              style: TextStyle(
                fontSize: 14,
                color: _err ? AppColors.bad : AppColors.muted,
              ),
            ),
            const Spacer(),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.4,
                children: [
                  for (final k in keys)
                    if (k.isEmpty)
                      const SizedBox.shrink()
                    else
                      Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: () => _press(k, me, s),
                          borderRadius: BorderRadius.circular(16),
                          child: Center(
                            child: k == 'del'
                                ? const Icon(
                                    LucideIcons.delete,
                                    size: 22,
                                    color: AppColors.fg,
                                  )
                                : Text(
                                    k,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.fg,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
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
    final me = s.staff.firstWhere((x) => x.id == 's2');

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
                  onPressed: () => s.setFlag(staffAuthed: false),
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

      content = Column(
        children: [
          Expanded(child: body),
          PgTabBar<_StaffTab>(
            value: _tab,
            onChanged: _setTab,
            items: [
              const PgTabItem(
                value: _StaffTab.today,
                label: 'Today',
                icon: LucideIcons.calendarDays,
              ),
              PgTabItem(
                value: _StaffTab.requests,
                label: 'Requests',
                icon: LucideIcons.inbox,
                badge: pending,
              ),
              const PgTabItem(
                value: _StaffTab.walkin,
                label: 'Walk-in',
                icon: LucideIcons.userPlus,
              ),
              const PgTabItem(
                value: _StaffTab.activity,
                label: 'Activity',
                icon: LucideIcons.activity,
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
    final me = s.staff.firstWhere((x) => x.id == 's2');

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
              Avatar(name: me.name, size: 42),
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
                icon: LucideIcons.logOut,
                label: 'End shift',
                onPressed: () => s.setFlag(staffAuthed: false),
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
