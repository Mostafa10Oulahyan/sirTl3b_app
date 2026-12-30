import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';

class VenueData {
  const VenueData({
    required this.store,
    required this.venuePitches,
    required this.venueBookings,
    required this.livePitches,
  });

  final AppStore store;
  final List<Pitch> venuePitches;
  final List<Booking> venueBookings;
  final List<Pitch> livePitches;
}

VenueData useVenue(BuildContext context, {bool listen = true}) {
  final s = listen ? context.watch<AppStore>() : context.read<AppStore>();
  final venuePitches =
      s.pitches.where((p) => p.tenantId == s.activeTenantId).toList();
  final ids = venuePitches.map((p) => p.id).toSet();
  final venueBookings =
      s.bookings.where((b) => ids.contains(b.pitchId)).toList();
  return VenueData(
    store: s,
    venuePitches: venuePitches,
    venueBookings: venueBookings,
    livePitches:
        venuePitches.where((p) => p.status == PitchStatus.published).toList(),
  );
}

class VenueBookingRow extends StatelessWidget {
  const VenueBookingRow({
    super.key,
    required this.b,
    required this.onOpen,
    this.showPrice = true,
    this.isLast = false,
  });

  final Booking b;
  final VoidCallback onOpen;
  final bool showPrice;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final barColor = switch (b.status) {
      BookingStatus.pending => AppColors.warn,
      BookingStatus.confirmed => AppColors.lime,
      BookingStatus.checkedIn => AppColors.sky,
      BookingStatus.completed => AppColors.ok,
      BookingStatus.cancelled || BookingStatus.expired =>
        Colors.white.withValues(alpha: 0.2),
      BookingStatus.rejected || BookingStatus.noShow => AppColors.bad,
    };

    return InkWell(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: isLast
            ? null
            : const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.line)),
              ),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    b.time,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.fg,
                    ),
                  ),
                  Text(
                    '${b.duration}m',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: b.customer.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                        if (b.source == BookingSource.walkIn)
                          const TextSpan(
                            text: ' · Walk-in',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${store.pitchById(b.pitchId).name}${showPrice ? ' · ${fmtDH(b.price)}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(status: b.status.key),
          ],
        ),
      ),
    );
  }
}

class CustomerStatsResult {
  const CustomerStatsResult({
    required this.count,
    required this.attended,
    required this.noShows,
    required this.rate,
    required this.spent,
    required this.history,
  });

  final int count;
  final int attended;
  final int noShows;
  final int rate;
  final int spent;
  final List<Booking> history;
}

CustomerStatsResult customerStats(
  List<Booking> bookings,
  String name, [
  AppStore? store,
]) {
  final mine = bookings.where((b) => b.customer.name == name).toList();
  final attended = mine
      .where((b) =>
          b.status == BookingStatus.completed ||
          b.status == BookingStatus.checkedIn)
      .length;
  final noShows = mine.where((b) {
    if (b.status != BookingStatus.noShow) return false;
    final disp = store?.disputeForBooking(b.id);
    if (disp != null &&
        (disp.status == DisputeStatus.open ||
            disp.status == DisputeStatus.accepted)) {
      return false;
    }
    return true;
  }).length;
  final rate = (attended + noShows) > 0
      ? ((attended / (attended + noShows)) * 100).round()
      : 100;
  final spent = mine
      .where((b) =>
          b.status == BookingStatus.completed ||
          b.status == BookingStatus.checkedIn)
      .fold<int>(0, (a, b) => a + b.price);
  return CustomerStatsResult(
    count: mine.length,
    attended: attended,
    noShows: noShows,
    rate: rate,
    spent: spent,
    history: mine,
  );
}

class VenueBookingDetails extends StatelessWidget {
  const VenueBookingDetails({
    super.key,
    required this.id,
    required this.actor,
    required this.onBack,
    this.canAccept = true,
    this.showRevenue = true,
  });

  final String id;
  final Role actor;
  final VoidCallback onBack;
  final bool canAccept;
  final bool showRevenue;

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final b = s.bookings.where((x) => x.id == id).firstOrNull;
    if (b == null) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          TopBar(title: const Text('Booking'), onBack: onBack),
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
              icon: LucideIcons.calendarX,
              title: 'Booking not found',
              body: 'This booking is no longer available.',
            ),
          ),
        ],
      );
    }
    final p = s.pitchById(b.pitchId);
    final cs = customerStats(v.venueBookings, b.customer.name, s);
    final dispute = s.disputeForBooking(b.id);

    void act(BookingStatus st, String msg) {
      s.setStatus(b.id, st, actor);
      s.toast(msg);
    }

    Widget? footer;
    if (b.status == BookingStatus.pending) {
      footer = canAccept
          ? Row(
              children: [
                PgButton(
                  variant: PgButtonVariant.danger,
                  size: PgButtonSize.lg,
                  onPressed: () => showPgDialog(
                    context: context,
                    title: 'Reject this request?',
                    body:
                        '${b.customer.name} will be notified and the ${b.time} slot reopens.',
                    confirmLabel: 'Reject',
                    tone: PgButtonVariant.danger,
                    onConfirm: () => act(
                      BookingStatus.rejected,
                      'Request declined · player notified',
                    ),
                  ),
                  child: const Text('Reject'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PgButton(
                    full: true,
                    size: PgButtonSize.lg,
                    icon: LucideIcons.circleCheck,
                    onPressed: () => act(
                      BookingStatus.confirmed,
                      'Booking confirmed · player notified',
                    ),
                    child: const Text('Accept booking'),
                  ),
                ),
              ],
            )
          : const Text(
              'Only managers can accept requests.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            );
    } else if (b.status == BookingStatus.confirmed) {
      footer = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (b.source == BookingSource.app) ...[
            PgButton(
              full: true,
              size: PgButtonSize.lg,
              icon: LucideIcons.scanLine,
              onPressed: () => showQrPinScannerSheet(
                context: context,
                actor: actor,
                preselectedBookingId: b.id,
              ),
              child: const Text('Check in (QR or PIN)'),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              PgButton(
                variant: PgButtonVariant.secondary,
                size: PgButtonSize.md,
                icon: LucideIcons.userX,
                onPressed: () => showPgDialog(
                  context: context,
                  title: 'Mark as no-show?',
                  body:
                      'Attendance was not recorded under venue policy. The player may open a dispute within 7 days.',
                  confirmLabel: 'Mark no-show',
                  tone: PgButtonVariant.danger,
                  onConfirm: () =>
                      act(BookingStatus.noShow, 'Marked as no-show'),
                ),
                child: const Text('No-show'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PgButton(
                  full: true,
                  variant: b.source == BookingSource.app
                      ? PgButtonVariant.outline
                      : PgButtonVariant.primary,
                  size: PgButtonSize.md,
                  icon: LucideIcons.userCheck,
                  onPressed: () => act(
                    BookingStatus.checkedIn,
                    '${b.customer.name} checked in manually',
                  ),
                  child: Text(
                    b.source == BookingSource.app
                        ? 'Manual override'
                        : 'Check in player',
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    } else if (b.status == BookingStatus.checkedIn) {
      footer = PgButton(
        full: true,
        size: PgButtonSize.lg,
        icon: LucideIcons.banknote,
        onPressed: () => act(
          BookingStatus.completed,
          'Match completed · ${fmtDH(b.price)} collected',
        ),
        child: Text('Complete & collect ${fmtDH(b.price)}'),
      );
    }

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: footer != null ? Footer(child: footer) : null,
      children: [
        TopBar(
          title: const Text('Booking'),
          subtitle: b.code,
          onBack: onBack,
          right: StatusBadge(status: b.status.key),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PgCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Avatar(name: b.customer.name, size: 50),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                                b.customer.email.isNotEmpty
                                    ? b.customer.email
                                    : (b.source == BookingSource.walkIn
                                        ? 'Walk-in reservation'
                                        : 'Verified Clerk player'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PgIconButton(
                          icon: LucideIcons.bell,
                          label: 'Notify player',
                          onPressed: () => unawaited(
                            s.notifyPlayer(
                              recipientId: b.customer.id,
                              recipientName: b.customer.name,
                              title: 'Reminder from ${p.name}',
                              body:
                                  'Your match (${b.code}) is scheduled for ${relDay(b.date)} at ${b.time}.',
                              bookingId: b.id,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (s.canActorCallBooking(b, actor)) ...[
                      const SizedBox(height: 12),
                      PgButton(
                        full: true,
                        size: PgButtonSize.sm,
                        variant: PgButtonVariant.outline,
                        icon: LucideIcons.phoneCall,
                        onPressed: () async {
                          try {
                            await s.startBookingCall(
                              booking: b,
                              actor: actor,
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
                        child: const Text('Call Player'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _statBox('Bookings', '${cs.count}'),
                        const SizedBox(width: 8),
                        _statBox('Attendance', '${cs.rate}%'),
                        const SizedBox(width: 8),
                        _statBox('No-shows', '${cs.noShows}'),
                      ],
                    ),
                  ],
                ),
              ),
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
                        '${b.time} – ${endTime(b.time, b.duration)} (${b.duration} min)',
                      ),
                    ),
                    InfoRow(
                      icon: LucideIcons.users,
                      label: const Text('Pitch'),
                      value: Text('${p.name} · ${p.format.label}'),
                    ),
                    InfoRow(
                      icon: LucideIcons.flag,
                      label: const Text('Source'),
                      value: Text(
                        b.source == BookingSource.walkIn
                            ? 'Walk-in at desk'
                            : 'SIR TL3B app',
                      ),
                    ),
                    InfoRow(
                      icon: LucideIcons.banknote,
                      label: const Text('Payment'),
                      value: b.paymentCollected
                          ? Text(
                              'Cash collected${showRevenue ? ' · ${fmtDH(b.price)}' : ''}',
                              style: const TextStyle(color: AppColors.ok),
                            )
                          : (b.status == BookingStatus.cancelled ||
                                  b.status == BookingStatus.rejected)
                              ? const Text('No charge')
                              : Text(
                                  'Collect ${fmtDH(b.price)} at desk',
                                  style: const TextStyle(color: AppColors.warn),
                                ),
                    ),
                    InfoRow(
                      icon: LucideIcons.userCheck,
                      label: const Text('Attendance'),
                      isLast: b.verificationMethod == null &&
                          !(b.status == BookingStatus.confirmed &&
                              b.source == BookingSource.app),
                      value: (b.status == BookingStatus.checkedIn ||
                              b.status == BookingStatus.completed)
                          ? const Text('Attended')
                          : b.status == BookingStatus.noShow
                              ? const Text(
                                  'No-show',
                                  style: TextStyle(color: AppColors.bad),
                                )
                              : const Text('Not yet arrived'),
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
                    if (b.status == BookingStatus.confirmed &&
                        b.source == BookingSource.app)
                      InfoRow(
                        icon: LucideIcons.qrCode,
                        label: const Text('Arrival pass'),
                        isLast: true,
                        value: PgButton(
                          size: PgButtonSize.sm,
                          variant: PgButtonVariant.ghost,
                          icon: LucideIcons.refreshCw,
                          onPressed: () => s.rotateBookingPass(
                            b.id,
                            actor: actor,
                            reason: 'staff_rotated',
                          ),
                          child: const Text('Rotate pass'),
                        ),
                      ),
                  ],
                ),
              ),
              if (dispute != null) ...[
                const SizedBox(height: 20),
                const Text(
                  'Attendance dispute',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.fg,
                  ),
                ),
                const SizedBox(height: 10),
                DisputeReviewCard(
                  dispute: dispute,
                  actor: actor,
                  canResolve: canAccept,
                ),
              ],
              const SizedBox(height: 20),
              const Text(
                'Timeline',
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _statBox(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.fg,
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class WalkInForm extends StatefulWidget {
  const WalkInForm({
    super.key,
    required this.actor,
    this.onBack,
    required this.onOpenBooking,
    this.canEditPrice = true,
    this.initPitchId,
    this.initDate,
    this.initTime,
  });

  final Role actor;
  final VoidCallback? onBack;
  final ValueChanged<String> onOpenBooking;
  final bool canEditPrice;
  final String? initPitchId;
  final String? initDate;
  final String? initTime;

  @override
  State<WalkInForm> createState() => _WalkInFormState();
}

class _WalkInFormState extends State<WalkInForm> {
  String _name = '';
  String? _pitchId;
  late String _date;
  String? _time;
  String _dur = '60';
  int? _priceOverride;
  bool _paid = false;
  String? _doneId;

  @override
  void initState() {
    super.initState();
    _pitchId = widget.initPitchId;
    _date = widget.initDate ?? dayKey(0);
    _time = widget.initTime;
  }

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final pitchId =
        _pitchId ?? v.livePitches.firstOrNull?.id ?? v.venuePitches.firstOrNull?.id;
    if (pitchId == null) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          if (widget.onBack != null)
            TopBar(title: const Text('Walk-in booking'), onBack: widget.onBack),
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
              icon: LucideIcons.calendarPlus,
              title: 'No pitches available',
              body: 'Create a pitch first before registering a walk-in booking.',
            ),
          ),
        ],
      );
    }
    final p = s.pitchById(pitchId);
    final durMin = int.parse(_dur);
    final auto =
        _time != null ? bookingTotalPrice(p, _date, _time!, durMin) : 0;
    final price = _priceOverride ?? auto;
    final free = s
        .slotsFor(pitchId, _date)
        .where((t) => s.canBook(pitchId, _date, t, durMin))
        .toList();
    final hrs = s.dayHours(pitchId, _date);

    if (_doneId != null) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          if (widget.onBack != null) TopBar(onBack: widget.onBack),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
            child: Column(
              children: [
                const SuccessMark(),
                const SizedBox(height: 24),
                const Text(
                  'Walk-in registered',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: AppColors.fg,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$_name · ${p.name} · ${relDay(_date)} $_time. The slot is now blocked on the marketplace.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                const SizedBox(height: 32),
                PgButton(
                  full: true,
                  size: PgButtonSize.lg,
                  onPressed: () => widget.onOpenBooking(_doneId!),
                  child: const Text('View booking'),
                ),
                const SizedBox(height: 8),
                PgButton(
                  full: true,
                  variant: PgButtonVariant.ghost,
                  onPressed: () => setState(() {
                    _doneId = null;
                    _name = '';
                    _time = null;
                  }),
                  child: const Text('Add another walk-in'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Screen(
      animate: widget.onBack != null
          ? ScreenAnimation.pushIn
          : ScreenAnimation.screenIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          onPressed: (_time == null || _name.trim().length < 2)
              ? null
              : () {
                  final b = s.addWalkIn(
                    pitchId: pitchId,
                    date: _date,
                    time: _time!,
                    duration: durMin,
                    price: price,
                    name: _name.trim(),
                    paid: _paid,
                    actor: widget.actor,
                  );
                  s.toast('Walk-in added to calendar');
                  setState(() => _doneId = b.id);
                },
          child: Text(
            'Register walk-in${_time != null ? ' · ${fmtDH(price)}' : ''}',
          ),
        ),
      ),
      children: [
        TopBar(
          title: const Text('New walk-in'),
          subtitle: 'Direct reservation at the desk',
          onBack: widget.onBack,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Field(
                  label: 'Customer name',
                  icon: LucideIcons.user,
                  placeholder: 'Full name or team',
                  value: _name,
                  onChanged: (val) => setState(() => _name = val),
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pitch',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final x in v.livePitches)
                          PgChip(
                            active: x.id == pitchId,
                            onTap: () => setState(() {
                              _pitchId = x.id;
                              _time = null;
                            }),
                            child: Text('${x.name} · ${x.format.label}'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Date',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.fg,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              DateStrip(
                value: _date,
                days: 7,
                onChanged: (d) => setState(() {
                  _date = d;
                  _time = null;
                }),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Time',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (free.isNotEmpty)
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 4,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.75,
                        children: [
                          for (final t in free)
                            GestureDetector(
                              onTap: () => setState(() {
                                _time = t;
                                _priceOverride = null;
                              }),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: _time == t
                                      ? (durMin == 120
                                          ? AppColors.sky
                                          : AppColors.lime)
                                      : AppColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _time == t
                                        ? (durMin == 120
                                            ? AppColors.sky
                                            : AppColors.lime)
                                        : AppColors.line,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  t,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: _time == t
                                        ? AppColors.ink
                                        : AppColors.fg,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          hrs.closed
                              ? 'Closed · ${hrs.reason}'
                              : 'No free slots on this day.',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Duration',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Segmented<String>(
                      value: _dur,
                      onChanged: (val) => setState(() {
                        _dur = val;
                        _time = null;
                        _priceOverride = null;
                      }),
                      options: const [
                        SegmentedOption(value: '60', label: Text('1h')),
                        SegmentedOption(value: '120', label: Text('2h')),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: PgCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.line),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Price',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.muted,
                              ),
                            ),
                            if (widget.canEditPrice)
                              StepperControl(
                                value: price,
                                onChanged: (val) =>
                                    setState(() => _priceOverride = val),
                              )
                            else
                              Text(
                                fmtDH(price),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Cash collected now',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  Text(
                                    'Checks the player in immediately',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Toggle(
                              on: _paid,
                              onChanged: (val) => setState(() => _paid = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({
    super.key,
    this.onBack,
    required this.onOpenBooking,
    this.showRevenue = true,
  });

  final VoidCallback? onBack;
  final ValueChanged<String> onOpenBooking;
  final bool showRevenue;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final names = v.venueBookings.map((b) => b.customer.name).toSet().toList();

    final rows = [
      for (final n in names)
        () {
          final st = customerStats(v.venueBookings, n);
          final dates = st.history.map((b) => b.date).toList()..sort();
          return (
            name: n,
            email: st.history.first.customer.email,
            visits: st.count,
            last: dates.last,
            spent: st.spent,
            rate: st.rate,
            history: st.history,
          );
        }(),
      if (v.store.useMockData)
        for (final c in buildExtraCustomers())
          (
            name: c.name,
            email: c.email,
            visits: c.visits,
            last: c.last,
            spent: c.visits * 230,
            rate: 100,
            history: <Booking>[],
          ),
    ]
        .where((c) => c.name.toLowerCase().contains(_q.toLowerCase()))
        .toList()
      ..sort((a, b) => b.visits.compareTo(a.visits));

    return Screen(
      animate: widget.onBack != null
          ? ScreenAnimation.pushIn
          : ScreenAnimation.screenIn,
      children: [
        TopBar(
          title: const Text('Customers'),
          subtitle: '${rows.length} players',
          onBack: widget.onBack,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Field(
            icon: LucideIcons.search,
            placeholder: 'Search by name',
            value: _q,
            onChanged: (val) => setState(() => _q = val),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: rows.isNotEmpty
              ? PgCard(
                  clip: true,
                  child: Column(
                    children: [
                      for (int i = 0; i < rows.length; i++)
                        InkWell(
                          onTap: () => _openSheet(context, rows[i], v.store),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: i < rows.length - 1
                                ? const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(color: AppColors.line),
                                    ),
                                  )
                                : null,
                            child: Row(
                              children: [
                                Avatar(name: rows[i].name, size: 40),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rows[i].name,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.fg,
                                        ),
                                      ),
                                      Text(
                                        '${rows[i].visits} bookings · last ${relDay(rows[i].last).toLowerCase()}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (rows[i].visits >= 3)
                                  const Tag(
                                    tone: TagTone.lime,
                                    child: Text('Regular'),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : const EmptyState(
                  icon: LucideIcons.users,
                  title: 'No customers found',
                  body: 'Try a different name.',
                ),
        ),
      ],
    );
  }

  void _openSheet(
    BuildContext context,
    ({
      String name,
      String email,
      int visits,
      String last,
      int spent,
      int rate,
      List<Booking> history,
    }) sel,
    AppStore s,
  ) {
    showPgSheet(
      context: context,
      title: sel.name,
      builder: (sheetCtx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PgButton(
            full: true,
            variant: PgButtonVariant.secondary,
            icon: LucideIcons.bell,
            onPressed: () {
              final latest = sel.history.firstOrNull;
              unawaited(
                s.notifyPlayer(
                  recipientId: latest?.customer.id ?? '',
                  recipientName: sel.name,
                  title: 'Message from ${s.business.name}',
                  body: 'We look forward to seeing you on the pitch soon!',
                  bookingId: latest?.id,
                ),
              );
            },
            child: const Text('Send booking reminder'),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _miniStat('Visits', '${sel.visits}'),
              const SizedBox(width: 8),
              _miniStat('Attendance', '${sel.rate}%'),
              const SizedBox(width: 8),
              widget.showRevenue
                  ? _miniStat('Spent', fmtDH(sel.spent))
                  : _miniStat('Last visit', relDay(sel.last)),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Booking history',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.fg,
            ),
          ),
          const SizedBox(height: 8),
          if (sel.history.isNotEmpty)
            PgCard(
              clip: true,
              child: Column(
                children: [
                  for (int i = 0; i < sel.history.length; i++)
                    VenueBookingRow(
                      b: sel.history[i],
                      showPrice: widget.showRevenue,
                      isLast: i == sel.history.length - 1,
                      onOpen: () {
                        Navigator.of(sheetCtx).pop();
                        widget.onOpenBooking(sel.history[i].id);
                      },
                    ),
                ],
              ),
            )
          else
            const Text(
              'Imported customer — no bookings on SIR TL3B yet.',
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.fg,
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class QuickAction extends StatelessWidget {
  const QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.forest,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 19, color: AppColors.lime),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
