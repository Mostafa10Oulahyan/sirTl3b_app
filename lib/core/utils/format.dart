import 'dart:math';
import 'package:intl/intl.dart';
import '../../data/models.dart';

String _pad2(int n) => n.toString().padLeft(2, '0');

String toKey(DateTime d) => '${d.year}-${_pad2(d.month)}-${_pad2(d.day)}';

String dayKey([int offset = 0]) {
  final now = DateTime.now();
  final d = DateTime(now.year, now.month, now.day).add(Duration(days: offset));
  return toKey(d);
}

DateTime fromKey(String k) {
  final parts = k.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

String fmtDate(String k, {bool weekdayOnly = false, bool monthYear = false}) {
  final d = fromKey(k);
  if (weekdayOnly) return DateFormat('EEEE').format(d);
  if (monthYear) return DateFormat('MMM y').format(d);
  return DateFormat('EEE, d MMM').format(d);
}

String fmtDateShort(String k) {
  final d = fromKey(k);
  return DateFormat('d MMM').format(d);
}

String relDay(String k) {
  if (k == dayKey(0)) return 'Today';
  if (k == dayKey(1)) return 'Tomorrow';
  if (k == dayKey(-1)) return 'Yesterday';
  return fmtDate(k);
}

bool isWeekend(String k) {
  final wd = fromKey(k).weekday; // Mon=1 .. Sun=7
  return wd == DateTime.saturday || wd == DateTime.sunday;
}

int hourOf(String t) => int.parse(t.substring(0, 2));

/// Minutes since midnight. A closing time of 00:00 or 24:00 means midnight (1440).
int toMin(String t, {bool isClose = false}) {
  final parts = t.split(':');
  final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 0) : 0;
  final min = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  final m = h * 60 + min;
  return (isClose && (m == 0 || h >= 24)) ? 1440 : m;
}

String fromMin(int m) => '${_pad2((m ~/ 60) % 24)}:${_pad2(m % 60)}';

/// Full 24-hour options (`00:00` .. `23:00` + closing `'00:00'` = midnight 24:00).
final List<String> allOpenHourOptions = [
  for (int i = 0; i < 24; i++) '${_pad2(i)}:00',
];

final List<String> allCloseHourOptions = [
  for (int i = 1; i < 24; i++) '${_pad2(i)}:00',
  '00:00',
];

final List<String> hourOptions = [
  for (int i = 0; i < 24; i++) '${_pad2(i)}:00',
  '00:00',
];

/// Monday-first weekday index (0 = Mon).
int weekdayIdx(String k) => fromKey(k).weekday - 1;

String addDays(String k, int n) {
  final d = fromKey(k).add(Duration(days: n));
  return toKey(d);
}

String endTime(String t, int dur) {
  final m = hourOf(t) * 60 + int.parse(t.substring(3)) + dur;
  return '${_pad2((m ~/ 60) % 24)}:${_pad2(m % 60)}';
}

bool isPeakHourForPitch(Pitch p, String time) {
  final h = hourOf(time);
  if (p.peakHours.isNotEmpty) return p.peakHours.contains(h);
  return h >= p.peakFrom;
}

bool isPeak(Pitch p, String date, String time) =>
    isWeekend(date) || isPeakHourForPitch(p, time);

int hourlyPrice(Pitch p, String date, String time) => isWeekend(date)
    ? p.weekendPrice
    : (isPeakHourForPitch(p, time) ? p.peakPrice : p.price);

/// Sums the exact hourly rate across every hour covered by a booking (handles
/// 1h / 2h bookings, peak-boundary transitions, and midnight crossings).
int bookingTotalPrice(
  Pitch p,
  String date,
  String startTime,
  int durationMinutes,
) {
  final steps = (durationMinutes / 60).ceil().clamp(1, 12);
  var curDate = date;
  var curHour = hourOf(startTime);
  var total = 0;
  for (var i = 0; i < steps; i++) {
    final t = '${_pad2(curHour)}:00';
    total += hourlyPrice(p, curDate, t);
    curHour += 1;
    if (curHour >= 24) {
      curHour = 0;
      curDate = addDays(curDate, 1);
    }
  }
  return total;
}

/// Formats a compact summary of a pitch's peak hours (e.g. `18:00–23:00`).
String formatPeakHoursSummary(Pitch p) {
  final hours = p.effectivePeakHours;
  if (hours.isEmpty) return 'None';
  if (hours.length == 24) return 'All 24 hours';
  final ranges = <String>[];
  int start = hours.first;
  int prev = hours.first;
  for (int i = 1; i < hours.length; i++) {
    final cur = hours[i];
    if (cur == prev + 1) {
      prev = cur;
    } else {
      ranges.add('${_pad2(start)}:00–${_pad2((prev + 1) % 24)}:00');
      start = cur;
      prev = cur;
    }
  }
  ranges.add('${_pad2(start)}:00–${_pad2((prev + 1) % 24)}:00');
  return ranges.join(', ');
}

String fmtDH(num n) => '${NumberFormat('#,##0', 'en_US').format(n.round())} DH';

String timeAgo(int tsMs) {
  final s = max(1, ((DateTime.now().millisecondsSinceEpoch - tsMs) / 1000).round());
  if (s < 60) return 'Just now';
  if (s < 3600) return '${s ~/ 60}m ago';
  if (s < 86400) return '${s ~/ 3600}h ago';
  return '${s ~/ 86400}d ago';
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final chars = parts.map((w) => w[0]).join();
  if (chars.isEmpty) return 'P';
  return chars.substring(0, min(2, chars.length)).toUpperCase();
}

final _rng = Random();
String bookingCode() {
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  final code = List.generate(6, (_) => chars[_rng.nextInt(chars.length)]).join();
  return 'PG-$code';
}

String jsPadStart(String input, int targetLength, String pad) {
  if (input.length >= targetLength) return input;
  final needed = targetLength - input.length;
  final repeated = (pad * ((needed / pad.length).ceil())).substring(0, needed);
  return '$repeated$input';
}
