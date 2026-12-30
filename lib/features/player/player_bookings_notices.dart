import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/i18n/app_l10n.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';
import 'player_home_explore.dart';

enum BookingTab {
  all,
  pending,
  confirmed,
  checkedIn,
  completed,
  expired,
  cancelled,
  rejected,
  noShow,
}

class MyBookingsTab extends StatelessWidget {
  const MyBookingsTab({
    super.key,
    required this.ctx,
    required this.tab,
    required this.setTab,
  });

  final PlayerCtx ctx;
  final BookingTab tab;
  final ValueChanged<BookingTab> setTab;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final mine = playerBookingsOf(s);
    final groups = <BookingTab, List<Booking>>{
      BookingTab.all: mine,
      BookingTab.pending:
          mine.where((b) => b.status == BookingStatus.pending).toList(),
      BookingTab.confirmed:
          mine.where((b) => b.status == BookingStatus.confirmed).toList(),
      BookingTab.checkedIn:
          mine.where((b) => b.status == BookingStatus.checkedIn).toList(),
      BookingTab.completed:
          mine.where((b) => b.status == BookingStatus.completed).toList(),
      BookingTab.expired:
          mine.where((b) => b.status == BookingStatus.expired).toList(),
      BookingTab.cancelled:
          mine.where((b) => b.status == BookingStatus.cancelled).toList(),
      BookingTab.rejected:
          mine.where((b) => b.status == BookingStatus.rejected).toList(),
      BookingTab.noShow:
          mine.where((b) => b.status == BookingStatus.noShow).toList(),
    };

    final list = [...groups[tab]!]..sort((a, b) {
        final cmp = '${a.date}${a.time}'.compareTo('${b.date}${b.time}');
        return (tab == BookingTab.all ||
                tab == BookingTab.completed ||
                tab == BookingTab.expired ||
                tab == BookingTab.cancelled ||
                tab == BookingTab.rejected ||
                tab == BookingTab.noShow)
            ? -cmp
            : cmp;
      });

    const emptyCopy = <BookingTab, (String, String)>{
      BookingTab.all: (
        'No bookings yet',
        'All your reservations across every status will show up here.',
      ),
      BookingTab.pending: (
        'Nothing pending',
        'Requests awaiting venue confirmation appear here.',
      ),
      BookingTab.confirmed: (
        'No confirmed matches',
        'Confirmed upcoming bookings will show up here.',
      ),
      BookingTab.checkedIn: (
        'No checked-in matches',
        'Matches currently checked in at the pitch appear here.',
      ),
      BookingTab.completed: (
        'No completed games yet',
        'Your match history will build up here.',
      ),
      BookingTab.expired: (
        'No expired bookings',
        'Bookings whose match time passed automatically expire here.',
      ),
      BookingTab.cancelled: (
        'No cancellations',
        'Great reliability — keep it up.',
      ),
      BookingTab.rejected: (
        'No declined requests',
        'Requests declined by a venue appear here.',
      ),
      BookingTab.noShow: (
        'No no-shows',
        'Clean attendance record — great job!',
      ),
    };

    final l10n = AppL10n.of(context);
    return Screen(
      children: [
        PageTitle(
          eyebrow: l10n('bookings.eyebrow'),
          title: l10n('bookings.title'),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final t in BookingTab.values) ...[
                PgChip(
                  active: tab == t,
                  onTap: () => setTab(t),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n('bookings.${t.name}')),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: tab == t
                              ? AppColors.ink.withValues(alpha: 0.15)
                              : Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${groups[t]!.length}',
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
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: list.isNotEmpty
              ? Column(
                  children: [
                    for (int i = 0; i < list.length; i++) ...[
                      _PlayerBookingCard(
                        b: list[i],
                        onOpen: () =>
                            ctx.nav.push('booking', {'id': list[i].id}),
                        onReview: () => ctx.nav.push(
                          'review',
                          {'bookingId': list[i].id},
                        ),
                      ),
                      if (i < list.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                )
              : EmptyState(
                  icon: LucideIcons.calendarDays,
                  title: emptyCopy[tab]!.$1,
                  body: emptyCopy[tab]!.$2,
                  action: 'Find a pitch',
                  onAction: () => ctx.openExplore(null),
                ),
        ),
      ],
    );
  }
}

class _PlayerBookingCard extends StatelessWidget {
  const _PlayerBookingCard({
    required this.b,
    required this.onOpen,
    required this.onReview,
  });

  final Booking b;
  final VoidCallback onOpen;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = s.pitchById(b.pitchId);

    return PgCard(
      clip: true,
      child: Column(
        children: [
          InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: PitchPhoto(
                      source: p.images.firstOrNull,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: AppColors.fg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusBadge(status: b.status.key),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.calendarDays,
                              size: 13,
                              color: AppColors.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${relDay(b.date)} · ${b.time}–${endTime(b.time, b.duration)}',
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
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(
                                    LucideIcons.mapPin,
                                    size: 13,
                                    color: AppColors.muted,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${p.area}, ${p.city}',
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
                            Text(
                              fmtDH(b.price),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (b.status == BookingStatus.completed && !b.reviewed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.lime.withValues(alpha: 0.05),
                border: const Border(top: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(LucideIcons.star, size: 15, color: AppColors.lime),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'How was your match?',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: AppColors.fg),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  PgButton(
                    size: PgButtonSize.sm,
                    onPressed: onReview,
                    child: const Text('Leave review'),
                  ),
                ],
              ),
            ),
          if (b.status == BookingStatus.confirmed &&
              s.passForBooking(b.id) != null)
            InkWell(
              onTap: onOpen,
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.lime.withValues(alpha: 0.06),
                  border: const Border(top: BorderSide(color: AppColors.line)),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.qrCode, size: 15, color: AppColors.lime),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Arrival QR & PIN pass ready',
                        style: TextStyle(fontSize: 13, color: AppColors.lime),
                      ),
                    ),
                    Text(
                      'Open pass →',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (b.status == BookingStatus.noShow)
            () {
              final disp = s.disputeForBooking(b.id);
              return Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: Row(
                  children: [
                    Icon(
                      disp == null ? LucideIcons.flag : LucideIcons.shieldAlert,
                      size: 14,
                      color: disp?.status == DisputeStatus.accepted
                          ? AppColors.ok
                          : AppColors.warn,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        disp == null
                            ? 'Attendance not recorded · Dispute available'
                            : 'No-show dispute · ${disp.status.label}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                    if (disp == null)
                      PgButton(
                        size: PgButtonSize.sm,
                        variant: PgButtonVariant.outline,
                        onPressed: () =>
                            showOpenDisputeSheet(context: context, booking: b),
                        child: const Text('Dispute'),
                      )
                    else
                      StatusBadge(status: disp.status.badgeKey),
                  ],
                ),
              );
            }(),
          if (b.status == BookingStatus.pending)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: const Row(
                children: [
                  Icon(LucideIcons.clock, size: 14, color: AppColors.warn),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Waiting for venue confirmation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: AppColors.warn),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class BookingDetailsScreen extends StatefulWidget {
  const BookingDetailsScreen({
    super.key,
    required this.id,
    required this.ctx,
  });

  final String id;
  final PlayerCtx ctx;

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AppStore>().loadPassForBooking(widget.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final b = s.bookings.where((x) => x.id == widget.id).firstOrNull;
    if (b == null) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          TopBar(title: const Text('Booking details'), onBack: widget.ctx.nav.pop),
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
              icon: LucideIcons.calendarX,
              title: 'Booking not found',
              body: 'This booking may have been removed or refreshed.',
            ),
          ),
        ],
      );
    }
    final p = s.pitchById(b.pitchId);
    final canCancel = b.status == BookingStatus.pending ||
        b.status == BookingStatus.confirmed;

    Widget footerChild;
    if (b.status == BookingStatus.completed && !b.reviewed) {
      footerChild = PgButton(
        full: true,
        size: PgButtonSize.lg,
        icon: LucideIcons.star,
        onPressed: () => widget.ctx.nav.push('review', {'bookingId': b.id}),
        child: const Text('Write a review'),
      );
    } else if (canCancel) {
      footerChild = Row(
        children: [
          PgButton(
            variant: PgButtonVariant.danger,
            size: PgButtonSize.lg,
            onPressed: () => showPgDialog(
              context: context,
              title: 'Cancel this booking?',
              body:
                  '${p.name} · ${relDay(b.date)} at ${b.time}. The slot will be released to other players.',
              confirmLabel: 'Yes, cancel',
              tone: PgButtonVariant.danger,
              onConfirm: () {
                s.cancelBooking(b.id);
                s.toast('Booking cancelled', ToastTone.info);
              },
            ),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PgButton(
              full: true,
              size: PgButtonSize.lg,
              icon: LucideIcons.navigation,
              onPressed: () => unawaited(openDirections(p, s)),
              child: const Text('Get directions'),
            ),
          ),
        ],
      );
    } else {
      footerChild = PgButton(
        full: true,
        size: PgButtonSize.lg,
        icon: LucideIcons.repeat2,
        onPressed: () => widget.ctx.nav.push('availability', {'id': p.id}),
        child: const Text('Book again'),
      );
    }

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(child: footerChild),
      children: [
        TopBar(
          title: const Text('Booking details'),
          subtitle: b.code,
          onBack: widget.ctx.nav.pop,
          right: PgIconButton(
            icon: LucideIcons.share2,
            label: 'Share',
            onPressed: () {
              final shareText =
                  'SIR TL3B Match · ${p.name} (${p.format.label})\n'
                  '${fmtDate(b.date)} · ${b.time}–${endTime(b.time, b.duration)}\n'
                  'Code: ${b.code} · ${p.address}, ${p.city}\n'
                  '${directionsUrl(p)}';
              Clipboard.setData(ClipboardData(text: shareText));
              s.toast('Booking invite copied to clipboard');
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PgCard(
                clip: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 128,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          PitchPhoto(
                            source: p.images.firstOrNull,
                            fit: BoxFit.cover,
                          ),
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [AppColors.surface, Colors.transparent],
                              ),
                            ),
                          ),
                          Positioned(
                            right: 12,
                            top: 12,
                            child: StatusBadge(status: b.status.key),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            '${p.address}, ${p.city}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (b.source == BookingSource.app &&
                  (b.status == BookingStatus.confirmed ||
                      b.status == BookingStatus.pending)) ...[
                const SizedBox(height: 16),
                BookingPassCard(booking: b),
              ],
              if (b.status == BookingStatus.noShow) ...[
                const SizedBox(height: 16),
                PlayerBookingDisputeBanner(booking: b),
              ],
              const SizedBox(height: 20),
              PgCard(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    InfoRow(
                      label: const Text('Booking ID'),
                      value: Text(
                        b.code,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          color: AppColors.lime,
                        ),
                      ),
                    ),
                    InfoRow(
                      icon: LucideIcons.calendarDays,
                      label: const Text('Date'),
                      value: Text(fmtDate(b.date)),
                    ),
                    InfoRow(
                      icon: LucideIcons.clock,
                      label: const Text('Time'),
                      value: Text(
                        '${b.time} – ${endTime(b.time, b.duration)}',
                      ),
                    ),
                    InfoRow(
                      icon: LucideIcons.users,
                      label: const Text('Pitch'),
                      value: Text('${p.format.label} · ${p.surface}'),
                    ),
                    InfoRow(
                      icon: LucideIcons.banknote,
                      label: const Text('Payment'),
                      isLast: b.verificationMethod == null,
                      value: b.paymentCollected
                          ? Text(
                              'Paid at venue · ${fmtDH(b.price)}',
                              style: const TextStyle(color: AppColors.ok),
                            )
                          : (b.status == BookingStatus.cancelled ||
                                  b.status == BookingStatus.rejected)
                              ? const Text('No charge')
                              : Text('Cash due · ${fmtDH(b.price)}'),
                    ),
                    if (b.verificationMethod != null)
                      InfoRow(
                        icon: LucideIcons.shieldCheck,
                        label: const Text('Verification'),
                        isLast: true,
                        value: StatusBadge(
                          status: b.verificationMethod!.badgeKey,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Venue contact',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              PgCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Avatar(name: p.name, size: 42, tone: AvatarTone.lime),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            '${p.area}, ${p.city}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PgIconButton(
                      icon: LucideIcons.navigation,
                      label: 'Venue directions',
                      onPressed: () => unawaited(openDirections(p, s)),
                    ),
                    if (s.canActorCallBooking(b, Role.player)) ...[
                      const SizedBox(width: 8),
                      PgButton(
                        size: PgButtonSize.sm,
                        icon: LucideIcons.phoneCall,
                        onPressed: () async {
                          try {
                            await s.startBookingCall(
                              booking: b,
                              actor: Role.player,
                            );
                            if (context.mounted) {
                              await showVoiceCallSheet(context);
                            }
                          } catch (e) {
                            s.toast(
                              e.toString().replaceFirst('Exception: ', ''),
                              ToastTone.error,
                            );
                          }
                        },
                        child: const Text('Call Owner'),
                      ),
                    ],
                  ],
                ),
              ),
              if (b.status == BookingStatus.pending) ...[
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Icon(LucideIcons.info, size: 13, color: AppColors.muted),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Voice call to the venue unlocks once your booking is accepted.',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              const Text(
                'Status',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 12),
              PgCard(
                padding: const EdgeInsets.all(16),
                child: Timeline(items: b.timeline),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cancellation policy',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Free cancellation up to 6 hours before kick-off. Late cancellations and no-shows are recorded on your reliability score.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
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
    );
  }
}

class NoticeList extends StatelessWidget {
  const NoticeList({
    super.key,
    required this.audience,
    required this.onOpen,
  });

  final NoticeAudience audience;
  final ValueChanged<Notice> onOpen;

  static (IconData, Color, Color) _iconMeta(NoticeType t) => switch (t) {
        NoticeType.confirmed => (
            LucideIcons.circleCheck,
            AppColors.lime,
            AppColors.lime.withValues(alpha: 0.1),
          ),
        NoticeType.rejected => (
            LucideIcons.circleX,
            AppColors.bad,
            AppColors.bad.withValues(alpha: 0.1),
          ),
        NoticeType.reminder => (
            LucideIcons.clock,
            AppColors.warn,
            AppColors.warn.withValues(alpha: 0.1),
          ),
        NoticeType.cancelled => (
            LucideIcons.circleX,
            AppColors.muted,
            Colors.white.withValues(alpha: 0.05),
          ),
        NoticeType.announcement => (
            LucideIcons.sparkles,
            const Color(0xFF7DD3FC),
            AppColors.sky.withValues(alpha: 0.1),
          ),
        NoticeType.request => (
            LucideIcons.bell,
            AppColors.warn,
            AppColors.warn.withValues(alpha: 0.1),
          ),
        NoticeType.review => (
            LucideIcons.star,
            AppColors.lime,
            AppColors.lime.withValues(alpha: 0.1),
          ),
        NoticeType.checkin => (
            LucideIcons.shieldCheck,
            const Color(0xFF7DD3FC),
            AppColors.sky.withValues(alpha: 0.1),
          ),
        NoticeType.dispute => (
            LucideIcons.flag,
            AppColors.warn,
            AppColors.warn.withValues(alpha: 0.1),
          ),
        NoticeType.passRotated => (
            LucideIcons.qrCode,
            AppColors.lime,
            AppColors.lime.withValues(alpha: 0.1),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final isPlayerOnly = !s.canAccessRole(Role.owner) &&
        !s.canAccessRole(Role.staff);
    final list = s.notices
        .where(
          (n) =>
              (audience == NoticeAudience.player && isPlayerOnly) ||
              n.audience == audience,
        )
        .toList();
    if (list.isEmpty) {
      return const EmptyState(
        icon: LucideIcons.bell,
        title: 'You’re all caught up',
        body: 'Booking updates and reminders will appear here.',
      );
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final today = list.where((n) => now - n.at < 86400000).toList();
    final earlier = list.where((n) => now - n.at >= 86400000).toList();

    Widget group(String title, List<Notice> items) {
      if (items.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: AppColors.muted,
                ),
              ),
            ),
            for (final n in items)
              () {
                final meta = _iconMeta(n.type);
                return InkWell(
                  onTap: () => onOpen(n),
                  child: Container(
                    color: !n.read
                        ? AppColors.lime.withValues(alpha: 0.03)
                        : Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: meta.$3,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Icon(meta.$1, size: 19, color: meta.$2),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      n.title,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    timeAgo(n.at),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                n.body,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!n.read) ...[
                          const SizedBox(width: 8),
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.lime,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }(),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        group('Today', today),
        group('Earlier', earlier),
      ],
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.ctx});
  final PlayerCtx ctx;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(
          title: const Text('Notifications'),
          onBack: ctx.nav.pop,
          right: PgButton(
            size: PgButtonSize.sm,
            variant: PgButtonVariant.ghost,
            onPressed: () => s.markRead(NoticeAudience.player),
            child: const Text('Mark all read'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: NoticeList(
            audience: NoticeAudience.player,
            onOpen: (n) {
              if (n.bookingId != null) {
                ctx.nav.push('booking', {'id': n.bookingId!});
              }
            },
          ),
        ),
      ],
    );
  }
}

class WriteReviewScreen extends StatefulWidget {
  const WriteReviewScreen({
    super.key,
    required this.bookingId,
    required this.ctx,
  });

  final String bookingId;
  final PlayerCtx ctx;

  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  int _rating = 0;
  final Map<String, int> _scores = {
    'quality': 0,
    'lighting': 0,
    'cleanliness': 0,
    'staff': 0,
  };
  List<String> _tags = [];
  String _text = '';
  bool _done = false;
  bool _loading = false;

  static const _categories = [
    ('quality', 'Pitch quality'),
    ('lighting', 'Lighting'),
    ('cleanliness', 'Cleanliness'),
    ('staff', 'Staff experience'),
  ];
  static const _labels = ['', 'Poor', 'Fair', 'Good', 'Great', 'Excellent!'];
  static const _standoutTags = [
    'Great turf',
    'Bright lighting',
    'Friendly staff',
    'Clean showers',
    'On time',
    'Easy parking',
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final b = s.bookings.where((x) => x.id == widget.bookingId).firstOrNull;
    if (b == null) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          TopBar(title: const Text('Write a review'), onBack: widget.ctx.nav.pop),
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
              icon: LucideIcons.star,
              title: 'Booking not found',
              body: 'Unable to load booking for review.',
            ),
          ),
        ],
      );
    }
    final p = s.pitchById(b.pitchId);

    if (_done) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
            child: Column(
              children: [
                const SuccessMark(),
                const SizedBox(height: 24),
                const Text(
                  'Thanks for your review!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.5,
                    color: AppColors.fg,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your feedback helps ${p.name} and thousands of players.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: AppColors.muted),
                ),
                const SizedBox(height: 28),
                PgCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          LucideIcons.zap,
                          size: 20,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '+50 XP earned',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            Text(
                              '${p.name} is now rated ${p.rating.toFixed(1)} from ${p.reviewCount} reviews',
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
                const SizedBox(height: 24),
                PgButton(
                  full: true,
                  size: PgButtonSize.lg,
                  icon: LucideIcons.trophy,
                  onPressed: () => widget.ctx.nav.replace('journey'),
                  child: const Text('See my progress'),
                ),
                const SizedBox(height: 4),
                PgButton(
                  full: true,
                  variant: PgButtonVariant.ghost,
                  onPressed: widget.ctx.nav.pop,
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          loading: _loading,
          onPressed: _rating == 0
              ? null
              : () {
                  setState(() => _loading = true);
                  Timer(const Duration(milliseconds: 700), () {
                    if (!mounted) return;
                    s.addReview(
                      pitchId: p.id,
                      bookingId: widget.bookingId,
                      rating: _rating,
                      scores: Map<String, int>.from(_scores),
                      text: _text.trim().isNotEmpty
                          ? _text.trim()
                          : '${_labels[_rating]} match at ${p.name}. ${_tags.join(', ')}',
                    );
                    setState(() {
                      _loading = false;
                      _done = true;
                    });
                  });
                },
          child: const Text('Submit review'),
        ),
      ),
      children: [
        TopBar(
          title: const Text('Write a review'),
          onBack: widget.ctx.nav.pop,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PgCard(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: PitchPhoto(
                        source: p.images.firstOrNull,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            '${fmtDate(b.date)} · ${b.time}',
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
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    const Text(
                      'How was your match overall?',
                      style: TextStyle(fontSize: 14, color: AppColors.muted),
                    ),
                    const SizedBox(height: 16),
                    StarInput(
                      value: _rating,
                      size: 40,
                      onChanged: (v) => setState(() => _rating = v),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 24,
                      child: Text(
                        _labels[_rating],
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lime,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PgCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    for (int i = 0; i < _categories.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: i < _categories.length - 1
                            ? const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.line),
                                ),
                              )
                            : null,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _categories[i].$2,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.fg,
                              ),
                            ),
                            StarInput(
                              size: 20,
                              value: _scores[_categories[i].$1] ?? 0,
                              onChanged: (v) => setState(
                                () => _scores[_categories[i].$1] = v,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'What stood out?',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _standoutTags)
                    PgChip(
                      active: _tags.contains(t),
                      onTap: () => setState(() {
                        _tags = _tags.contains(t)
                            ? _tags.where((x) => x != t).toList()
                            : [..._tags, t];
                      }),
                      child: Text(t),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              TextArea(
                label: 'Your review',
                value: _text,
                onChanged: (v) => setState(() => _text = v),
                placeholder:
                    'Tell other players about the pitch, lighting, staff…',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension _NumFmt on double {
  String toFixed(int n) => toStringAsFixed(n);
}

class FavoritesTab extends StatelessWidget {
  const FavoritesTab({super.key, required this.ctx});
  final PlayerCtx ctx;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final list =
        s.favorites.map(s.maybePitchById).whereType<Pitch>().toList();

    return Screen(
      children: [
        PageTitle(eyebrow: '${list.length} saved', title: 'Favorites'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: list.isNotEmpty
              ? Column(
                  children: [
                    for (int i = 0; i < list.length; i++) ...[
                      PgCard(
                        clip: true,
                        child: Column(
                          children: [
                            InkWell(
                              onTap: () =>
                                  ctx.nav.push('pitch', {'id': list[i].id}),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: PitchPhoto(
                                        source: list[i].images.firstOrNull,
                                        width: 84,
                                        height: 84,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  list[i].name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 15,
                                                    color: AppColors.fg,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Rating(value: list[i].rating),
                                            ],
                                          ),
                                          Text(
                                            '${list[i].area}, ${list[i].city} · ${list[i].format.label}',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          RichText(
                                            text: TextSpan(
                                              style: const TextStyle(
                                                fontSize: 14,
                                                color: AppColors.fg,
                                              ),
                                              children: [
                                                TextSpan(
                                                  text: '${list[i].price} DH',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const TextSpan(
                                                  text: '/h',
                                                  style: TextStyle(
                                                    color: AppColors.muted,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text:
                                                      '  ${s.availableCount(list[i].id)} slots today',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lime,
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
                            Container(
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: AppColors.line),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      onTap: () => s.toggleFavorite(list[i].id),
                                      child: const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 10),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.favorite_rounded,
                                              size: 15,
                                              color: AppColors.lime,
                                            ),
                                            SizedBox(width: 6),
                                            Text(
                                              'Saved',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 36,
                                    color: AppColors.line,
                                  ),
                                  Expanded(
                                    child: InkWell(
                                      onTap: () => ctx.nav.push(
                                        'availability',
                                        {'id': list[i].id},
                                      ),
                                      child: const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 10),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              LucideIcons.zap,
                                              size: 15,
                                              color: AppColors.lime,
                                            ),
                                            SizedBox(width: 6),
                                            Text(
                                              'Quick book',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.lime,
                                              ),
                                            ),
                                          ],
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
                      if (i < list.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                )
              : EmptyState(
                  icon: LucideIcons.heart,
                  title: 'No saved pitches',
                  body:
                      'Tap the heart on any pitch to keep it here for quick booking.',
                  action: 'Explore pitches',
                  onAction: () => ctx.openExplore(null),
                ),
        ),
      ],
    );
  }
}
