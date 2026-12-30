import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/i18n/app_l10n.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';
import '../venue/venue_widgets.dart';

enum OwnerTab { dashboard, calendar, requests, pitches, more }

class OwnerHeader extends StatelessWidget {
  const OwnerHeader({super.key, required this.nav});
  final NavStack nav;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final unread = s.notices
        .where((n) => n.audience == NoticeAudience.owner && !n.read)
        .length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          Avatar(name: s.business.name, size: 42, tone: AvatarTone.lime),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => showWorkspaceSwitcherSheet(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            s.business.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          LucideIcons.chevronsUpDown,
                          size: 14,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                    Text(
                      'Owner · ${planById(s.plan.id).name} plan · Tap to switch',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PgIconButton(
            icon: LucideIcons.scanLine,
            label: 'Scan QR',
            onPressed: () => showQrPinScannerSheet(
              context: context,
              actor: Role.owner,
              onVerifiedBooking: (id) => nav.push('booking', {'id': id}),
            ),
          ),
          const SizedBox(width: 8),
          PgIconButton(
            icon: LucideIcons.bell,
            label: 'Notifications',
            badge: unread,
            onPressed: () => nav.push('notifications'),
          ),
        ],
      ),
    );
  }
}

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key, required this.nav, required this.setTab});
  final NavStack nav;
  final ValueChanged<OwnerTab> setTab;

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  String _range = 'week';

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final today = dayKey(0);
    final todays = v.venueBookings
        .where((b) =>
            b.date == today &&
            (b.status == BookingStatus.confirmed ||
                b.status == BookingStatus.checkedIn ||
                b.status == BookingStatus.completed))
        .toList();
    final revenue = todays.fold<int>(0, (a, b) => a + b.price);
    final pending = v.venueBookings
        .where((b) => b.status == BookingStatus.pending)
        .toList();
    final free = v.livePitches.fold<int>(
      0,
      (a, p) => a + s.availableCount(p.id),
    );
    final upcoming = v.venueBookings
        .where((b) =>
            b.date == today &&
            (b.status == BookingStatus.confirmed ||
                b.status == BookingStatus.checkedIn ||
                b.status == BookingStatus.pending))
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));

    int dayRevenue(String k) => v.venueBookings
        .where((b) =>
            b.date == k &&
            (b.status == BookingStatus.confirmed ||
                b.status == BookingStatus.checkedIn ||
                b.status == BookingStatus.completed))
        .fold<int>(0, (a, b) => a + b.price);

    final weekVals = <double>[
      for (int i = 0; i < 7; i++) dayRevenue(dayKey(i - 6)).toDouble(),
    ];
    final weekLabels = [
      for (int i = 0; i < 7; i++)
        DateFormat('EEEEE').format(fromKey(dayKey(i - 6))),
    ];

    final now = DateTime.now();
    final monthVals = <double>[
      for (int i = 0; i < 6; i++)
        () {
          final m = DateTime(now.year, now.month - 5 + i, 1);
          return v.venueBookings
              .where((b) {
                if (b.status != BookingStatus.confirmed &&
                    b.status != BookingStatus.checkedIn &&
                    b.status != BookingStatus.completed) {
                  return false;
                }
                final dt = fromKey(b.date);
                return dt.year == m.year && dt.month == m.month;
              })
              .fold<int>(0, (a, b) => a + b.price)
              .toDouble();
        }(),
    ];
    final monthLabels = [
      for (int i = 0; i < 6; i++)
        DateFormat('MMM').format(DateTime(now.year, now.month - 5 + i, 1)),
    ];

    final vals = _range == 'week' ? weekVals : monthVals;
    final total = vals.fold<double>(0, (a, b) => a + b);
    final recent =
        s.activity.where((a) => a.role != 'admin').take(5).toList();

    return Screen(
      children: [
        OwnerHeader(nav: widget.nav),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE, d MMMM').format(fromKey(today)).toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.68,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppL10n.of(context)('owner.today_glance'),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                  color: AppColors.fg,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Stat(
                      label: 'Today’s revenue',
                      value: Text(fmtDH(revenue)),
                      sub: Text(
                        todays.isEmpty
                            ? 'No confirmed bookings today'
                            : '${todays.length} confirmed today',
                        style: const TextStyle(color: AppColors.lime),
                      ),
                      icon: LucideIcons.wallet,
                      accent: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Stat(
                      label: 'Bookings today',
                      value: Text('${todays.length}'),
                      sub: Text('${v.livePitches.length} pitches live'),
                      icon: LucideIcons.calendarDays,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => widget.setTab(OwnerTab.requests),
                      child: Stat(
                        label: 'Pending requests',
                        value: Text(
                          '${pending.length}',
                          style: TextStyle(
                            color: pending.isNotEmpty
                                ? AppColors.warn
                                : AppColors.fg,
                          ),
                        ),
                        sub: Text(
                          pending.isNotEmpty ? 'Tap to review' : 'All caught up',
                        ),
                        icon: LucideIcons.inbox,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => widget.setTab(OwnerTab.calendar),
                      child: Stat(
                        label: 'Free slots today',
                        value: Text('$free'),
                        sub: const Text('Across all pitches'),
                        icon: LucideIcons.clock,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (pending.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: GestureDetector(
              onTap: () => widget.setTab(OwnerTab.requests),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warn.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.warn.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.warn,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        LucideIcons.bell,
                        size: 19,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${pending.length} booking request${pending.length > 1 ? 's' : ''} waiting',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            'Oldest: ${pending.last.customer.name} · ${timeAgo(pending.last.createdAt)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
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
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.scanLine,
                  label: 'Scan QR',
                  onTap: () => showQrPinScannerSheet(
                    context: context,
                    actor: Role.owner,
                    onVerifiedBooking: (id) =>
                        widget.nav.push('booking', {'id': id}),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.userPlus,
                  label: 'Walk-in',
                  onTap: () => widget.nav.push('walkin'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.ban,
                  label: 'Block slot',
                  onTap: () => widget.setTab(OwnerTab.calendar),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.trendingUp,
                  label: 'Analytics',
                  onTap: () => widget.nav.push('analytics'),
                ),
              ),
            ],
          ),
        ),
        Section(
          title: 'Today’s matches',
          action: 'Calendar',
          onAction: () => widget.setTab(OwnerTab.calendar),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: upcoming.isNotEmpty
                ? PgCard(
                    clip: true,
                    child: Column(
                      children: [
                        for (int i = 0; i < upcoming.length; i++)
                          VenueBookingRow(
                            b: upcoming[i],
                            isLast: i == upcoming.length - 1,
                            onOpen: () => widget.nav
                                .push('booking', {'id': upcoming[i].id}),
                          ),
                      ],
                    ),
                  )
                : const PgCard(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'No more matches today.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: AppColors.muted),
                    ),
                  ),
          ),
        ),
        Section(
          title: 'Revenue overview',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: PgCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _range == 'week'
                                  ? 'Last 7 days'
                                  : 'Last 6 months',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              fmtDH(total),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            Text(
                              total > 0
                                  ? 'Based on confirmed & completed bookings'
                                  : 'No revenue recorded in this period',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        child: Segmented<String>(
                          value: _range,
                          onChanged: (val) => setState(() => _range = val),
                          options: const [
                            SegmentedOption(value: 'week', label: Text('W')),
                            SegmentedOption(value: 'month', label: Text('M')),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (total <= 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'Not enough booking data yet to display revenue bars.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                    )
                  else
                    BarChart(
                      values: vals,
                      labels: _range == 'week' ? weekLabels : monthLabels,
                      format: fmtDH,
                    ),
                ],
              ),
            ),
          ),
        ),
        Section(
          title: 'Recent activity',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: PgCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (int i = 0; i < recent.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: i < recent.length - 1
                          ? const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: AppColors.line),
                              ),
                            )
                          : null,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: recent[i].role == 'player'
                                  ? AppColors.warn
                                  : recent[i].role == 'staff'
                                      ? AppColors.sky
                                      : AppColors.lime,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  recent[i].text,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.35,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Text(
                                  timeAgo(recent[i].at),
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
      ],
    );
  }
}

class RequestsTab extends StatefulWidget {
  const RequestsTab({super.key, required this.nav});
  final NavStack nav;

  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> {
  String _tab = 'pending';
  String _historyStatusFilter = 'all';
  String _reason = 'Slot no longer available';

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final pending = v.venueBookings
        .where((b) => b.status == BookingStatus.pending)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final disputes = s.venueDisputes;
    final openDisputes =
        disputes.where((d) => d.status == DisputeStatus.open).length;

    final allVenueBookings = [...v.venueBookings]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final filteredHistory = _historyStatusFilter == 'all'
        ? allVenueBookings
        : allVenueBookings
            .where((b) => b.status.key == _historyStatusFilter)
            .toList();

    final statusFilters = <(String, String, int)>[
      ('all', 'All', allVenueBookings.length),
      (
        BookingStatus.pending.key,
        'Pending',
        allVenueBookings.where((b) => b.status == BookingStatus.pending).length,
      ),
      (
        BookingStatus.confirmed.key,
        'Confirmed',
        allVenueBookings
            .where((b) => b.status == BookingStatus.confirmed)
            .length,
      ),
      (
        BookingStatus.checkedIn.key,
        'Checked in',
        allVenueBookings
            .where((b) => b.status == BookingStatus.checkedIn)
            .length,
      ),
      (
        BookingStatus.completed.key,
        'Completed',
        allVenueBookings
            .where((b) => b.status == BookingStatus.completed)
            .length,
      ),
      (
        BookingStatus.cancelled.key,
        'Cancelled',
        allVenueBookings
            .where((b) => b.status == BookingStatus.cancelled)
            .length,
      ),
      (
        BookingStatus.rejected.key,
        'Declined',
        allVenueBookings
            .where((b) => b.status == BookingStatus.rejected)
            .length,
      ),
      (
        BookingStatus.noShow.key,
        'No-show',
        allVenueBookings.where((b) => b.status == BookingStatus.noShow).length,
      ),
      (
        BookingStatus.expired.key,
        'Expired',
        allVenueBookings
            .where((b) => b.status == BookingStatus.expired)
            .length,
      ),
    ];

    return Screen(
      children: [
        const PageTitle(eyebrow: 'Booking inbox', title: 'Requests'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Segmented<String>(
            value: _tab,
            onChanged: (val) => setState(() => _tab = val),
            options: [
              SegmentedOption(
                value: 'pending',
                label: const Text('Pending'),
                count: pending.length,
              ),
              SegmentedOption(
                value: 'disputes',
                label: const Text('Disputes'),
                count: openDisputes,
              ),
              SegmentedOption(
                value: 'history',
                label: const Text('All bookings'),
                count: allVenueBookings.length,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: _tab == 'pending'
              ? (pending.isNotEmpty
                  ? Column(
                      children: [
                        for (final b in pending) ...[
                          () {
                            final p = s.pitchById(b.pitchId);
                            final visits = v.venueBookings
                                .where((x) =>
                                    x.customer.name == b.customer.name &&
                                    x.status == BookingStatus.completed)
                                .length;
                            return PgCard(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  InkWell(
                                    onTap: () => widget.nav
                                        .push('booking', {'id': b.id}),
                                    child: Row(
                                      children: [
                                        Avatar(
                                          name: b.customer.name,
                                          size: 44,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                b.customer.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 15,
                                                  color: AppColors.fg,
                                                ),
                                              ),
                                              Text(
                                                visits > 0
                                                    ? '$visits completed visits · reliable'
                                                    : 'First booking at your venue',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          timeAgo(b.createdAt),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.ink,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: GridView.count(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 8,
                                      crossAxisSpacing: 12,
                                      childAspectRatio: 3.1,
                                      children: [
                                        _infoCell(
                                          'WHEN',
                                          '${relDay(b.date)} · ${b.time}',
                                        ),
                                        _infoCell('PITCH', p.name),
                                        _infoCell(
                                          'DURATION',
                                          '${b.duration} min',
                                        ),
                                        _infoCell(
                                          'TOTAL',
                                          fmtDH(b.price),
                                          lime: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      PgIconButton(
                                        icon: LucideIcons.bell,
                                        label: 'Notify player',
                                        onPressed: () => unawaited(
                                          s.notifyPlayer(
                                            recipientId: b.customer.id,
                                            recipientName: b.customer.name,
                                            title: 'Update from ${s.business.name}',
                                            body:
                                                'Regarding your booking request at ${p.name} (${relDay(b.date)} · ${b.time}).',
                                            bookingId: b.id,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: PgButton(
                                          full: true,
                                          variant: PgButtonVariant.secondary,
                                          icon: LucideIcons.x,
                                          onPressed: () => _openRejectDialog(
                                            context,
                                            s,
                                            b,
                                          ),
                                          child: const Text('Reject'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: PgButton(
                                          full: true,
                                          icon: LucideIcons.circleCheck,
                                          onPressed: () {
                                            s.setStatus(
                                              b.id,
                                              BookingStatus.confirmed,
                                              Role.owner,
                                            );
                                            s.toast(
                                              'Confirmed · ${b.customer.name} notified',
                                            );
                                          },
                                          child: const Text('Accept'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }(),
                          const SizedBox(height: 12),
                        ],
                      ],
                    )
                  : const EmptyState(
                      icon: LucideIcons.inbox,
                      title: 'You’re all caught up',
                      body:
                          'New booking requests from players will land here instantly.',
                    ))
              : _tab == 'disputes'
                  ? (disputes.isNotEmpty
                      ? Column(
                          children: [
                            for (int i = 0; i < disputes.length; i++) ...[
                              DisputeReviewCard(
                                dispute: disputes[i],
                                actor: Role.owner,
                                onOpenBooking: (bid) =>
                                    widget.nav.push('booking', {'id': bid}),
                              ),
                              if (i < disputes.length - 1)
                                const SizedBox(height: 12),
                            ],
                          ],
                        )
                      : const EmptyState(
                          icon: LucideIcons.shieldCheck,
                          title: 'No attendance disputes',
                          body:
                              'Player no-show disputes for this workspace appear here.',
                        ))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 36,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final f in statusFilters) ...[
                                PgChip(
                                  active: _historyStatusFilter == f.$1,
                                  onTap: () => setState(
                                    () => _historyStatusFilter = f.$1,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(f.$2),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _historyStatusFilter == f.$1
                                              ? AppColors.ink
                                                  .withValues(alpha: 0.15)
                                              : Colors.white
                                                  .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          '${f.$3}',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (filteredHistory.isNotEmpty)
                          PgCard(
                            clip: true,
                            child: Column(
                              children: [
                                for (int i = 0; i < filteredHistory.length; i++)
                                  VenueBookingRow(
                                    b: filteredHistory[i],
                                    isLast: i == filteredHistory.length - 1,
                                    onOpen: () => widget.nav.push(
                                      'booking',
                                      {'id': filteredHistory[i].id},
                                    ),
                                  ),
                              ],
                            ),
                          )
                        else
                          const EmptyState(
                            icon: LucideIcons.inbox,
                            title: 'No matching reservations',
                            body:
                                'No bookings match the selected status filter.',
                          ),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _infoCell(String label, String val, {bool lime = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 0.8,
            color: AppColors.muted,
          ),
        ),
        Text(
          val,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: lime ? AppColors.lime : AppColors.fg,
          ),
        ),
      ],
    );
  }

  void _openRejectDialog(BuildContext context, AppStore s, Booking b) {
    showPgDialog(
      context: context,
      title: 'Decline request?',
      body:
          '${b.customer.name} · ${relDay(b.date)} ${b.time}. The player will be notified.',
      confirmLabel: 'Decline',
      tone: PgButtonVariant.danger,
      content: StatefulBuilder(
        builder: (_, setSt) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in const [
              'Slot no longer available',
              'Maintenance',
              'Private event',
            ])
              PgChip(
                active: _reason == r,
                onTap: () {
                  setState(() => _reason = r);
                  setSt(() {});
                },
                child: Text(r),
              ),
          ],
        ),
      ),
      onConfirm: () {
        s.setStatus(b.id, BookingStatus.rejected, Role.owner);
        s.toast('Request declined · player notified', ToastTone.info);
      },
    );
  }
}
