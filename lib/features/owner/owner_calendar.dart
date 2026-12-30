import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';
import '../venue/venue_widgets.dart';

enum _CalView { day, week, month }

const double _hourH = 64;
const double _weekCellH = 26;

class _DayStats {
  const _DayStats({
    required this.closed,
    required this.reason,
    required this.open,
    required this.close,
    required this.bookings,
    required this.pending,
    required this.occ,
    required this.free,
  });

  final bool closed;
  final String reason;
  final int open;
  final int close;
  final List<Booking> bookings;
  final int pending;
  final int occ;
  final int free;
}

class OwnerCalendarTab extends StatefulWidget {
  const OwnerCalendarTab({super.key, required this.nav});
  final NavStack nav;

  @override
  State<OwnerCalendarTab> createState() => _OwnerCalendarTabState();
}

class _OwnerCalendarTabState extends State<OwnerCalendarTab> {
  _CalView _view = _CalView.day;
  String _pitchId = 'all';
  String _date = dayKey(0);
  final ScrollController _dayScrollCtrl = ScrollController();
  String? _lastAutoScrollKey;

  @override
  void dispose() {
    _dayScrollCtrl.dispose();
    super.dispose();
  }

  static Color _statusColor(BookingStatus st) => switch (st) {
        BookingStatus.confirmed => AppColors.lime,
        BookingStatus.checkedIn => AppColors.sky,
        BookingStatus.completed => AppColors.ok,
        BookingStatus.pending => AppColors.warn,
        BookingStatus.noShow => AppColors.bad,
        _ => AppColors.muted,
      };

  static bool _liveBooking(Booking b) =>
      b.status != BookingStatus.cancelled &&
      b.status != BookingStatus.rejected &&
      b.status != BookingStatus.expired;

  static int _minutesNow() {
    final d = DateTime.now();
    return d.hour * 60 + d.minute;
  }

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final pitches = v.livePitches;
    final cols = _pitchId == 'all'
        ? pitches
        : pitches.where((p) => p.id == _pitchId).toList();
    final ids = cols.map((c) => c.id).toSet();
    final today = dayKey(0);

    List<Booking> bookingsOn(String k) {
      return v.venueBookings
          .where((b) =>
              b.date == k && ids.contains(b.pitchId) && _liveBooking(b))
          .toList()
        ..sort((a, b) => a.time.compareTo(b.time));
    }

    _DayStats stats(String k) {
      final hrs = cols.map((c) => s.dayHours(c.id, k)).toList();
      final openList = hrs.where((h) => !h.closed).toList();
      final openMin = openList.fold<int>(0, (a, h) => a + h.close - h.open);
      final bs = bookingsOn(k);
      final bookedMin = bs.fold<int>(0, (a, b) => a + b.duration);
      final free = cols.fold<int>(
        0,
        (a, c) =>
            a +
            s
                .slotsFor(c.id, k)
                .where((t) => s.slotState(c.id, k, t) == SlotState.available)
                .length,
      );
      String reason = '';
      for (final h in hrs) {
        if (h.closed) {
          reason = h.reason;
          break;
        }
      }
      return _DayStats(
        closed: openList.isEmpty,
        reason: reason,
        open: openList.isEmpty
            ? 9 * 60
            : openList.map((h) => h.open).reduce(min),
        close: openList.isEmpty
            ? 24 * 60
            : openList.map((h) => h.close).reduce(max),
        bookings: bs,
        pending: bs.where((b) => b.status == BookingStatus.pending).length,
        occ: openMin > 0 ? min(100, ((bookedMin / openMin) * 100).round()) : 0,
        free: free,
      );
    }

    void openDay(String k) {
      setState(() {
        _date = k;
        _view = _CalView.day;
      });
    }

    void shift(int n) {
      if (_view == _CalView.day) {
        setState(() => _date = addDays(_date, n));
      } else if (_view == _CalView.week) {
        setState(() => _date = addDays(_date, 7 * n));
      } else {
        final d = fromKey(_date);
        setState(() => _date = toKey(DateTime(d.year, d.month + n, 1)));
      }
    }

    final weekStart = addDays(_date, -weekdayIdx(_date));
    final label = switch (_view) {
      _CalView.day => DateFormat('EEEE, d MMMM').format(fromKey(_date)),
      _CalView.week =>
        '${fmtDateShort(weekStart)} – ${fmtDateShort(addDays(weekStart, 6))}',
      _CalView.month => DateFormat('MMMM y').format(fromKey(_date)),
    };

    String blockReason(String pid, String t) {
      for (final b in s.blocks) {
        if (b.pitchId == pid && b.date == _date && b.time == t) {
          return b.reason;
        }
      }
      return 'Blocked';
    }

    Widget legend() {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _legendItem(AppColors.lime, 'Confirmed'),
            _legendItem(AppColors.warn, 'Pending'),
            _legendItem(AppColors.sky, 'Checked in'),
            _legendItem(AppColors.ok, 'Completed'),
            _legendItem(
              Colors.white.withValues(alpha: 0.08),
              'Closed / blocked',
              striped: true,
            ),
          ],
        ),
      );
    }

    void openSlotSheet(String pid, String time) {
      final slotSt = s.slotState(pid, _date, time);
      showPgSheet(
        context: context,
        title: '${s.pitchById(pid).name} · $time',
        builder: (sheetCtx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${DateFormat('EEEE, d MMMM').format(fromKey(_date))} · $time–${endTime(time, 60)}',
                style: const TextStyle(fontSize: 14, color: AppColors.muted),
              ),
            ),
            if (slotSt == SlotState.blocked) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 14, color: AppColors.fg),
                    children: [
                      const TextSpan(
                        text: 'Reason: ',
                        style: TextStyle(color: AppColors.muted),
                      ),
                      TextSpan(text: blockReason(pid, time)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              PgButton(
                full: true,
                icon: LucideIcons.calendarDays,
                onPressed: () {
                  s.toggleBlock(pid, _date, time);
                  Navigator.of(sheetCtx).pop();
                },
                child: const Text('Reopen slot for booking'),
              ),
            ] else ...[
              PgButton(
                full: true,
                icon: LucideIcons.userPlus,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  widget.nav.push('walkin', {
                    'pitchId': pid,
                    'date': _date,
                    'time': time,
                  });
                },
                child: Text('Add walk-in at $time'),
              ),
              const SizedBox(height: 8),
              PgButton(
                full: true,
                variant: PgButtonVariant.secondary,
                icon: LucideIcons.wrench,
                onPressed: () {
                  s.toggleBlock(pid, _date, time, 'Maintenance');
                  Navigator.of(sheetCtx).pop();
                },
                child: const Text('Block for maintenance'),
              ),
              const SizedBox(height: 8),
              PgButton(
                full: true,
                variant: PgButtonVariant.secondary,
                icon: LucideIcons.calendarOff,
                onPressed: () {
                  s.toggleBlock(pid, _date, time, 'Private event');
                  Navigator.of(sheetCtx).pop();
                },
                child: const Text('Block for private event'),
              ),
            ],
          ],
        ),
      );
    }

    Widget renderDay() {
      final st = stats(_date);
      final week = [for (int i = 0; i < 7; i++) addDays(weekStart, i)];

      final strip = Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Row(
          children: [
            for (int i = 0; i < week.length; i++) ...[
              () {
                final k = week[i];
                final dSt = stats(k);
                final active = k == _date;
                final d = fromKey(k);
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _date = k),
                    child: Container(
                      height: 66,
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.lime
                            : dSt.closed
                                ? Colors.white.withValues(alpha: 0.035)
                                : AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active ? AppColors.lime : AppColors.line,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            DateFormat('EEE').format(d).toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: active
                                  ? AppColors.ink.withValues(alpha: 0.7)
                                  : AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              height: 1,
                              color: active
                                  ? AppColors.ink
                                  : k == today
                                      ? AppColors.lime
                                      : AppColors.fg,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 6,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (!dSt.closed)
                                  for (final b in dSt.bookings.take(4))
                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: active
                                            ? AppColors.ink.withValues(alpha: 0.6)
                                            : _statusColor(b.status),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }(),
              if (i < week.length - 1) const SizedBox(width: 6),
            ],
          ],
        ),
      );

      final summary = Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: PgCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: st.closed
                          ? AppColors.bad.withValues(alpha: 0.1)
                          : AppColors.forest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      st.closed ? LucideIcons.calendarOff : LucideIcons.clock,
                      size: 19,
                      color: st.closed ? AppColors.bad : AppColors.lime,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          st.closed
                              ? 'Closed all day'
                              : 'Open ${fromMin(st.open)} – ${fromMin(st.close)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                        Text(
                          st.closed
                              ? st.reason
                              : 'Your ${fmtDate(_date, weekdayOnly: true)} opening hours',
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
                  PgButton(
                    size: PgButtonSize.sm,
                    variant: PgButtonVariant.secondary,
                    icon: LucideIcons.pencil,
                    onPressed: () => widget.nav.push('availability'),
                    child: const Text('Hours'),
                  ),
                ],
              ),
              if (!st.closed) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.only(top: 16),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.line)),
                  ),
                  child: Row(
                    children: [
                      _dayMetric('Bookings', '${st.bookings.length}'),
                      _dayMetric(
                        'Pending',
                        '${st.pending}',
                        warn: st.pending > 0,
                      ),
                      _dayMetric('Free slots', '${st.free}'),
                      _dayMetric('Booked', '${st.occ}%'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );

      if (st.closed) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            strip,
            summary,
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: st.bookings.isNotEmpty
                  ? Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.warn.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.warn.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.calendarOff,
                                size: 18,
                                color: AppColors.warn,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${st.bookings.length} booking${st.bookings.length > 1 ? 's' : ''} fall on a closed day. Contact the players or reopen this day.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.fg.withValues(alpha: 0.85),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        PgCard(
                          clip: true,
                          child: Column(
                            children: [
                              for (int i = 0; i < st.bookings.length; i++)
                                VenueBookingRow(
                                  b: st.bookings[i],
                                  isLast: i == st.bookings.length - 1,
                                  onOpen: () => widget.nav.push(
                                    'booking',
                                    {'id': st.bookings[i].id},
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : PgCard(
                      child: EmptyState(
                        icon: LucideIcons.calendarOff,
                        title: 'Venue closed',
                        body:
                            'Players can’t book this day. You can change it in your opening hours.',
                        action: 'Edit opening hours',
                        onAction: () => widget.nav.push('availability'),
                      ),
                    ),
            ),
          ],
        );
      }

      final hrs = [
        for (final c in cols) (c: c, h: s.dayHours(c.id, _date)),
      ];
      final bs = st.bookings;
      final opens = hrs.where((x) => !x.h.closed).toList();
      final minOpen = opens.isEmpty
          ? 9 * 60
          : [
              ...opens.map((x) => x.h.open),
              ...bs.map((b) => toMin(b.time)),
            ].reduce(min);
      final maxClose = opens.isEmpty
          ? 24 * 60
          : [
              ...opens.map((x) => x.h.close),
              ...bs.map((b) => toMin(b.time) + b.duration),
            ].reduce(max);
      final start = (minOpen / 60).floor() * 60;
      final end = (maxClose / 60).ceil() * 60;

      double y(int m) => ((m - start) / 60.0) * _hourH;
      final markCount = ((end - start) ~/ 60) + 1;
      final marks = [for (int i = 0; i < markCount; i++) start + i * 60];
      final now = _minutesNow();
      final isToday = _date == today;
      final showNow = isToday && now >= start && now <= end;

      final autoKey = '$_date-$_pitchId-${_view.name}';
      if (_lastAutoScrollKey != autoKey) {
        _lastAutoScrollKey = autoKey;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_dayScrollCtrl.hasClients) return;
          final targetMin = showNow
              ? now
              : (bs.isNotEmpty ? toMin(bs.first.time) : start);
          final offset = max(0.0, y(targetMin) - 160);
          _dayScrollCtrl.jumpTo(
            min(offset, _dayScrollCtrl.position.maxScrollExtent),
          );
        });
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          strip,
          summary,
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (cols.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(left: 48, bottom: 8),
                    child: Row(
                      children: [
                        for (int i = 0; i < hrs.length; i++) ...[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hrs[i].c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Text(
                                  hrs[i].h.closed
                                      ? 'Closed'
                                      : '${fromMin(hrs[i].h.open)}–${fromMin(hrs[i].h.close)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i < hrs.length - 1) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                Container(
                  constraints: const BoxConstraints(maxHeight: 540),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.line),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    controller: _dayScrollCtrl,
                    padding: const EdgeInsets.fromLTRB(0, 12, 8, 12),
                    child: SizedBox(
                      height: y(end) + 14,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (final m in marks)
                                  Positioned(
                                    left: 8,
                                    top: y(m) - 7,
                                    child: Text(
                                      fromMin(m),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                if (showNow)
                                  Positioned(
                                    left: 4,
                                    top: y(now) - 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.bad,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        fromMin(now),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (final m in marks)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    top: y(m),
                                    child: Container(
                                      height: 1,
                                      color: AppColors.line,
                                    ),
                                  ),
                                Row(
                                  children: [
                                    for (int ci = 0; ci < hrs.length; ci++) ...[
                                      Expanded(
                                        child: Stack(
                                          children: [
                                            if (hrs[ci].h.closed)
                                              const Positioned.fill(
                                                child: _StripedBox(),
                                              )
                                            else ...[
                                              if (hrs[ci].h.open > start)
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  top: 0,
                                                  height: y(hrs[ci].h.open),
                                                  child: const _StripedBox(),
                                                ),
                                              if (hrs[ci].h.close < end)
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  top: y(hrs[ci].h.close),
                                                  bottom: 0,
                                                  child: const _StripedBox(),
                                                ),
                                            ],
                                            if (isToday && now > start)
                                              Positioned(
                                                left: 0,
                                                right: 0,
                                                top: 0,
                                                height: y(min(now, end)),
                                                child: IgnorePointer(
                                                  child: Container(
                                                    color: AppColors.ink
                                                        .withValues(alpha: 0.5),
                                                  ),
                                                ),
                                              ),
                                            for (final t in s.slotsFor(
                                              hrs[ci].c.id,
                                              _date,
                                            ))
                                              () {
                                                final stSlot = s.slotState(
                                                  hrs[ci].c.id,
                                                  _date,
                                                  t,
                                                );
                                                final top = y(toMin(t)) + 2;
                                                if (stSlot ==
                                                    SlotState.available) {
                                                  return Positioned(
                                                    left: 0,
                                                    right: 0,
                                                    top: top,
                                                    height: _hourH - 4,
                                                    child: GestureDetector(
                                                      onTap: () =>
                                                          openSlotSheet(
                                                        hrs[ci].c.id,
                                                        t,
                                                      ),
                                                      child: Container(
                                                        decoration:
                                                            BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8),
                                                          border: Border.all(
                                                            color: Colors.white
                                                                .withValues(
                                                                    alpha: 0.1),
                                                          ),
                                                        ),
                                                        child: Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: [
                                                            Icon(
                                                              LucideIcons.plus,
                                                              size: 14,
                                                              color: AppColors
                                                                  .muted
                                                                  .withValues(
                                                                      alpha:
                                                                          0.7),
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              t,
                                                              style: TextStyle(
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                color: AppColors
                                                                    .muted
                                                                    .withValues(
                                                                        alpha:
                                                                            0.7),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }
                                                if (stSlot ==
                                                    SlotState.blocked) {
                                                  return Positioned(
                                                    left: 0,
                                                    right: 0,
                                                    top: top,
                                                    height: _hourH - 4,
                                                    child: GestureDetector(
                                                      onTap: () =>
                                                          openSlotSheet(
                                                        hrs[ci].c.id,
                                                        t,
                                                      ),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8),
                                                          border: Border.all(
                                                            color:
                                                                AppColors.line,
                                                          ),
                                                        ),
                                                        child: Stack(
                                                          children: [
                                                            const Positioned.fill(
                                                              child:
                                                                  _StripedBox(),
                                                            ),
                                                            Center(
                                                              child: Row(
                                                                children: [
                                                                  const Icon(
                                                                    LucideIcons
                                                                        .wrench,
                                                                    size: 12,
                                                                    color: AppColors
                                                                        .muted,
                                                                  ),
                                                                  const SizedBox(
                                                                    width: 6,
                                                                  ),
                                                                  Expanded(
                                                                    child: Text(
                                                                      blockReason(
                                                                        hrs[ci]
                                                                            .c
                                                                            .id,
                                                                        t,
                                                                      ),
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                      style:
                                                                          const TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        fontWeight:
                                                                            FontWeight
                                                                                .w500,
                                                                        color: AppColors
                                                                            .muted,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }
                                                return const SizedBox.shrink();
                                              }(),
                                            for (final b in bs.where(
                                              (x) => x.pitchId == hrs[ci].c.id,
                                            ))
                                              () {
                                                final hgt =
                                                    (b.duration / 60.0) *
                                                            _hourH -
                                                        4;
                                                final past = isToday &&
                                                    toMin(b.time) + b.duration <
                                                        now;
                                                final col =
                                                    _statusColor(b.status);
                                                return Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  top: y(toMin(b.time)) + 2,
                                                  height: hgt,
                                                  child: Opacity(
                                                    opacity: past ? 0.6 : 1,
                                                    child: GestureDetector(
                                                      onTap: () => widget.nav
                                                          .push('booking',
                                                              {'id': b.id}),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 6,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: col.withValues(
                                                            alpha: 0.14,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8),
                                                          border: Border(
                                                            left: BorderSide(
                                                              color: col,
                                                              width: 3,
                                                            ),
                                                          ),
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              b.customer.name,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 13,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color:
                                                                    AppColors.fg,
                                                              ),
                                                            ),
                                                            Text(
                                                              '${b.time}–${endTime(b.time, b.duration)}${b.source == BookingSource.walkIn ? ' · Walk-in' : ''}',
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                color: AppColors
                                                                    .fg
                                                                    .withValues(
                                                                        alpha:
                                                                            0.7),
                                                              ),
                                                            ),
                                                            if (hgt > 72)
                                                              Padding(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .only(
                                                                  top: 4,
                                                                ),
                                                                child: Text(
                                                                  b.status.key
                                                                      .replaceAll(
                                                                          '-',
                                                                          ' '),
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: AppColors
                                                                        .fg
                                                                        .withValues(
                                                                            alpha:
                                                                                0.8),
                                                                  ),
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }(),
                                          ],
                                        ),
                                      ),
                                      if (ci < hrs.length - 1)
                                        const SizedBox(width: 8),
                                    ],
                                  ],
                                ),
                                if (showNow)
                                  Positioned(
                                    left: -4,
                                    right: 0,
                                    top: y(now) - 4,
                                    child: IgnorePointer(
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                              color: AppColors.bad,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          Expanded(
                                            child: Container(
                                              height: 2,
                                              color: AppColors.bad,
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
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Tap a free slot to add a walk-in or block it. Striped areas are outside your opening hours.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                legend(),
              ],
            ),
          ),
        ],
      );
    }

    Widget renderWeek() {
      final ds = [
        for (int i = 0; i < 7; i++)
          () {
            final k = addDays(weekStart, i);
            return (k: k, s: stats(k));
          }(),
      ];
      final openDays = ds.where((d) => !d.s.closed).toList();
      final allB = ds.expand((d) => d.s.bookings).toList();
      final minM = [
        ...openDays.map((d) => d.s.open),
        ...allB.map((b) => toMin(b.time)),
        17 * 60,
      ].reduce(min);
      final maxM = [
        ...openDays.map((d) => d.s.close),
        ...allB.map((b) => toMin(b.time) + b.duration),
        18 * 60,
      ].reduce(max);
      final start = (minM / 60).floor() * 60;
      final end = (maxM / 60).ceil() * 60;
      final rowsCount = max(1, (end - start) ~/ 60);
      final rows = [for (int i = 0; i < rowsCount; i++) start + i * 60];
      final avg = openDays.isNotEmpty
          ? (openDays.fold<int>(0, (a, d) => a + d.s.occ) / openDays.length)
              .round()
          : 0;

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _weekStat('Bookings', '${allB.length}'),
                const SizedBox(width: 8),
                _weekStat('Avg. booked', '$avg%'),
                const SizedBox(width: 8),
                _weekStat('Closed days', '${7 - openDays.length}'),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 52),
                  child: SizedBox(
                    width: 28,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final m in rows)
                          SizedBox(
                            height: _weekCellH + 3,
                            child: Text(
                              fromMin(m).substring(0, 2),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                for (int di = 0; di < ds.length; di++) ...[
                  () {
                    final item = ds[di];
                    final d = fromKey(item.k);
                    final active = item.k == _date;
                    return Expanded(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: () => openDay(item.k),
                            child: Container(
                              height: 46,
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.lime
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    DateFormat('EEEEE')
                                        .format(d)
                                        .toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: active
                                          ? AppColors.ink
                                          : item.k == today
                                              ? AppColors.lime
                                              : AppColors.muted,
                                    ),
                                  ),
                                  Text(
                                    '${d.day}',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: active
                                          ? AppColors.ink
                                          : item.k == today
                                              ? AppColors.lime
                                              : AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (item.s.closed)
                            GestureDetector(
                              onTap: () => openDay(item.k),
                              child: Container(
                                height: rows.length * (_weekCellH + 3) - 3,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.line),
                                ),
                                child: const Stack(
                                  children: [
                                    Positioned.fill(child: _StripedBox()),
                                    Center(
                                      child: RotatedBox(
                                        quarterTurns: 1,
                                        child: Text(
                                          'CLOSED',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 1.4,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            for (final m in rows)
                              GestureDetector(
                                onTap: () => openDay(item.k),
                                child: Container(
                                  height: _weekCellH,
                                  margin: const EdgeInsets.only(bottom: 3),
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Row(
                                    children: [
                                      for (final c in cols)
                                        Expanded(
                                          child: () {
                                            Booking? found;
                                            for (final x in item.s.bookings) {
                                              if (x.pitchId == c.id &&
                                                  toMin(x.time) <= m &&
                                                  m <
                                                      toMin(x.time) +
                                                          x.duration) {
                                                found = x;
                                                break;
                                              }
                                            }
                                            final st = s.slotState(
                                              c.id,
                                              item.k,
                                              fromMin(m),
                                            );
                                            final Color bg;
                                            if (found != null) {
                                              bg = _statusColor(found.status);
                                            } else if (st ==
                                                SlotState.blocked) {
                                              return const _StripedBox();
                                            } else if (st == SlotState.closed) {
                                              bg = Colors.transparent;
                                            } else if (st == SlotState.past) {
                                              bg = Colors.white
                                                  .withValues(alpha: 0.025);
                                            } else {
                                              bg = Colors.white
                                                  .withValues(alpha: 0.08);
                                            }
                                            return Container(color: bg);
                                          }(),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          const SizedBox(height: 4),
                          Text(
                            item.s.closed ? '–' : '${item.s.bookings.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }(),
                  if (di < ds.length - 1) const SizedBox(width: 4),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${cols.length > 1 ? 'Each cell is split by pitch. ' : ''}Rows follow your opening hours. Tap a day to open its timeline.',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            legend(),
          ],
        ),
      );
    }

    Widget renderMonth() {
      final d0 = fromKey(_date);
      final y0 = d0.year;
      final m0 = d0.month;
      final lead = weekdayIdx(toKey(DateTime(y0, m0, 1)));
      final daysInMonth = DateTime(y0, m0 + 1, 0).day;
      final ds = [
        for (int i = 0; i < daysInMonth; i++)
          () {
            final k = toKey(DateTime(y0, m0, i + 1));
            return (k: k, s: stats(k));
          }(),
      ];
      final total = ds.fold<int>(0, (a, d) => a + d.s.bookings.length);
      final sorted = [...ds]
        ..sort((a, b) => b.s.bookings.length.compareTo(a.s.bookings.length));
      final busiest = sorted.isNotEmpty ? sorted.first : null;
      final closedDays = ds.where((d) => d.s.closed).toList();

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (final w in weekdays)
                  Expanded(
                    child: Text(
                      w.substring(0, 2).toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.85,
              children: [
                for (int i = 0; i < lead; i++) const SizedBox.shrink(),
                for (final item in ds)
                  () {
                    final k = item.k;
                    final st = item.s;
                    final active = k == _date;
                    final isT = k == today;
                    final dayNum = fromKey(k).day;
                    return GestureDetector(
                      onTap: () => openDay(k),
                      child: Container(
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.lime.withValues(alpha: 0.1)
                              : st.closed
                                  ? Colors.white.withValues(alpha: 0.03)
                                  : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active || isT
                                ? AppColors.lime
                                : AppColors.line,
                          ),
                        ),
                        child: Stack(
                          children: [
                            if (st.closed)
                              const Positioned.fill(child: _StripedBox()),
                            Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$dayNum',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: (st.closed ||
                                              k.compareTo(today) < 0)
                                          ? AppColors.fg.withValues(alpha: 0.45)
                                          : AppColors.fg,
                                    ),
                                  ),
                                  if (st.closed)
                                    const Padding(
                                      padding: EdgeInsets.only(top: 3),
                                      child: Icon(
                                        LucideIcons.calendarOff,
                                        size: 13,
                                        color: AppColors.muted,
                                      ),
                                    )
                                  else if (st.bookings.isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(top: 2),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.lime
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '${st.bookings.length}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.lime,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (!st.closed)
                              Positioned(
                                left: 6,
                                right: 6,
                                bottom: 6,
                                child: Container(
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: st.occ / 100.0,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: AppColors.lime
                                            .withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }(),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Number = bookings · bar = share of opening hours booked · tap a day for details.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Stat(
                    label: 'Bookings this month',
                    value: Text('$total'),
                    icon: LucideIcons.calendarDays,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Stat(
                    label: 'Busiest day',
                    value: Text(
                      busiest != null && busiest.s.bookings.isNotEmpty
                          ? fmtDateShort(busiest.k)
                          : '—',
                    ),
                    sub: busiest != null && busiest.s.bookings.isNotEmpty
                        ? Text('${busiest.s.bookings.length} bookings')
                        : null,
                    icon: LucideIcons.trendingUp,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Closed this month',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.fg,
              ),
            ),
            const SizedBox(height: 8),
            if (closedDays.isNotEmpty)
              PgCard(
                clip: true,
                child: Column(
                  children: [
                    for (int i = 0; i < closedDays.length; i++)
                      InkWell(
                        onTap: () => openDay(closedDays[i].k),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: i < closedDays.length - 1
                              ? const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: AppColors.line),
                                  ),
                                )
                              : null,
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.warn.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  LucideIcons.calendarOff,
                                  size: 17,
                                  color: AppColors.warn,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      DateFormat('EEEE, d MMMM')
                                          .format(fromKey(closedDays[i].k)),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                    Text(
                                      closedDays[i].s.reason,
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
                                size: 17,
                                color: AppColors.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              )
            else
              const PgCard(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Open every day this month.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              ),
            legend(),
          ],
        ),
      );
    }

    return Screen(
      children: [
        PageTitle(
          eyebrow: 'Your bookings',
          title: 'Calendar',
          right: PgButton(
            size: PgButtonSize.sm,
            variant: PgButtonVariant.secondary,
            onPressed: _date == today ? null : () => setState(() => _date = today),
            child: const Text('Today'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Segmented<_CalView>(
                value: _view,
                onChanged: (val) => setState(() => _view = val),
                options: const [
                  SegmentedOption(value: _CalView.day, label: Text('Day')),
                  SegmentedOption(value: _CalView.week, label: Text('Week')),
                  SegmentedOption(value: _CalView.month, label: Text('Month')),
                ],
              ),
              if (pitches.length > 1) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      PgChip(
                        active: _pitchId == 'all',
                        onTap: () => setState(() => _pitchId = 'all'),
                        child: const Text('All pitches'),
                      ),
                      const SizedBox(width: 8),
                      for (final p in pitches) ...[
                        PgChip(
                          active: _pitchId == p.id,
                          onTap: () => setState(() => _pitchId = p.id),
                          child: Text(p.name),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  PgIconButton(
                    icon: LucideIcons.chevronLeft,
                    label: 'Previous',
                    onPressed: () => shift(-1),
                  ),
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  PgIconButton(
                    icon: LucideIcons.chevronRight,
                    label: 'Next',
                    onPressed: () => shift(1),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_view == _CalView.day)
          renderDay()
        else if (_view == _CalView.week)
          renderWeek()
        else
          renderMonth(),
      ],
    );
  }

  Widget _dayMetric(String label, String val, {bool warn = false}) {
    return Expanded(
      child: Column(
        children: [
          Text(
            val,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: warn ? AppColors.warn : AppColors.fg,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _weekStat(String label, String val) {
    return Expanded(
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
              val,
              style: const TextStyle(
                fontSize: 18,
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

  Widget _legendItem(Color c, String label, {bool striped = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: striped ? null : c,
            borderRadius: BorderRadius.circular(2),
            border: striped ? Border.all(color: AppColors.line) : null,
          ),
          child: striped ? const _StripedBox() : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.muted),
        ),
      ],
    );
  }
}

class _StripedBox extends StatelessWidget {
  const _StripedBox();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: CustomPaint(painter: _StripesPainter()),
    );
  }
}

class _StripesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 4;
    for (double d = -size.height; d < size.width + size.height; d += 12) {
      canvas.drawLine(
        Offset(d, size.height),
        Offset(d + size.height, 0),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
