import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';
import 'player_home_explore.dart';

class PitchDetailsScreen extends StatefulWidget {
  const PitchDetailsScreen({super.key, required this.id, required this.ctx});

  final String id;
  final PlayerCtx ctx;

  @override
  State<PitchDetailsScreen> createState() => _PitchDetailsScreenState();
}

class _PitchDetailsScreenState extends State<PitchDetailsScreen> {
  int _img = 0;
  bool _more = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<AppStore>().loadReviewsForPitch(widget.id));
    });
  }

  void _openReviewsSheet(BuildContext context, AppStore s, Pitch p) {
    unawaited(s.loadReviewsForPitch(widget.id, forceRefresh: true));
    showPgSheet(
      context: context,
      title: 'Reviews · ${p.name}',
      builder: (sheetCtx) {
        final liveStore = sheetCtx.watch<AppStore>();
        final liveReviews = liveStore.reviews
            .where((r) => r.pitchId == widget.id && !r.flagged)
            .toList();
        final loading = liveStore.isReviewsLoading(widget.id);
        if (loading && liveReviews.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.lime,
              ),
            ),
          );
        }
        if (liveReviews.isEmpty) {
          return const EmptyState(
            icon: LucideIcons.star,
            title: 'No written reviews yet',
            body:
                'Verified players can leave a review after completing a match at this pitch.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in liveReviews) ...[
              ReviewItem(r: r),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = s.pitchById(widget.id);
    final list = s.reviews
        .where((r) => r.pitchId == widget.id && !r.flagged)
        .toList();
    final reviewsLoading = s.isReviewsLoading(widget.id);
    final reviewTotal = list.isNotEmpty ? list.length : p.reviewCount;
    final avgRating = list.isNotEmpty
        ? list.fold<int>(0, (sum, r) => sum + r.rating) / list.length
        : p.rating;
    final today = dayKey(0);
    final tomorrow = addDays(today, 1);
    final todayHours = s.dayHours(widget.id, today);
    final tomorrowHours = s.dayHours(widget.id, tomorrow);
    final isToday24h =
        !todayHours.closed && todayHours.open == 0 && todayHours.close == 1440;
    final todaySlots = <({String date, String time, bool nextDay})>[
      for (final t in s
          .slotsFor(widget.id, today)
          .where((t) => s.slotState(widget.id, today, t) != SlotState.past))
        (date: today, time: t, nextDay: false),
      if (isToday24h && !tomorrowHours.closed && tomorrowHours.open == 0)
        for (final t in s
            .slotsFor(widget.id, tomorrow)
            .where((t) => hourOf(t) < 6))
          (date: tomorrow, time: t, nextDay: true),
    ];
    final dist = [5, 4, 3, 2, 1].map((star) {
      if (list.isNotEmpty) {
        final count = list.where((r) => r.rating == star).length;
        return (s: star, pct: (count / list.length) * 100);
      }
      return (s: star, pct: 0.0);
    }).toList();
    final fav = s.favorites.contains(widget.id);

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'From',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(color: AppColors.fg),
                      children: [
                        TextSpan(
                          text: '${p.price} DH',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const TextSpan(
                          text: ' / hour',
                          style: TextStyle(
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
            Expanded(
              child: PgButton(
                full: true,
                size: PgButtonSize.lg,
                onPressed: () =>
                    widget.ctx.nav.push('availability', {'id': widget.id}),
                child: const Text('Book now'),
              ),
            ),
          ],
        ),
      ),
      children: [
        SizedBox(
          height: 340,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PitchPhoto(
                source: p.images.isNotEmpty
                    ? p.images[_img % p.images.length]
                    : null,
                fit: BoxFit.cover,
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: p.images.isEmpty
                          ? null
                          : () => setState(() => _img =
                              (_img - 1 + p.images.length) % p.images.length),
                    ),
                  ),
                  const Spacer(),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: p.images.isEmpty
                          ? null
                          : () => setState(
                              () => _img = (_img + 1) % p.images.length),
                    ),
                  ),
                ],
              ),
              IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.4),
                        Colors.transparent,
                        AppColors.ink,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    PgIconButton(
                      icon: LucideIcons.chevronLeft,
                      label: 'Back',
                      onPressed: widget.ctx.nav.pop,
                    ),
                    Row(
                      children: [
                        PgIconButton(
                          icon: LucideIcons.share2,
                          label: 'Share',
                          onPressed: () {
                            final text =
                                'Play football at ${p.name} (${p.format.label}) — ${p.city} · From ${p.price} DH/h\n${directionsUrl(p)}';
                            Clipboard.setData(ClipboardData(text: text));
                            s.toast('Pitch details & link copied');
                          },
                        ),
                        const SizedBox(width: 8),
                        PgIconButton(
                          icon: fav ? Icons.favorite_rounded : LucideIcons.heart,
                          label: 'Save',
                          active: fav,
                          onPressed: () => s.toggleFavorite(widget.id),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (int i = 0; i < p.images.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 6,
                        width: i == _img ? 20 : 6,
                        decoration: BoxDecoration(
                          color: i == _img
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Tag(tone: TagTone.lime, child: Text(p.format.label)),
                  const SizedBox(width: 6),
                  Tag(child: Text(p.surface)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                p.name,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                  letterSpacing: -0.5,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  GestureDetector(
                    onTap: () => _openReviewsSheet(context, s, p),
                    child: Rating(
                      value: avgRating,
                      count: reviewTotal,
                      large: true,
                    ),
                  ),
                  const Text('·', style: TextStyle(color: AppColors.muted)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 14,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${p.area}, ${p.city}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const Text('·', style: TextStyle(color: AppColors.muted)),
                  Text(
                    '${p.distance} km',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    _fact(LucideIcons.users, 'Format', p.format.label),
                    Container(width: 1, height: 42, color: AppColors.line),
                    _fact(
                      LucideIcons.clock,
                      'Today',
                      todayHours.closed
                          ? 'Closed'
                          : isToday24h
                              ? 'Open 24/7'
                              : '${fromMin(todayHours.open)}–${fromMin(todayHours.close)}',
                    ),
                    Container(width: 1, height: 42, color: AppColors.line),
                    _fact(LucideIcons.wallet, 'Payment', 'At venue'),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'About this pitch',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                p.description,
                maxLines: _more ? null : 2,
                overflow: _more ? null : TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: AppColors.fg.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () => setState(() => _more = !_more),
                  child: Text(
                    _more ? 'Show less' : 'Read more',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.lime,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Facilities',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 3.4,
                children: [
                  for (final fc in p.facilities)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            facilityIcon[fc] ?? LucideIcons.sparkles,
                            size: 17,
                            color: AppColors.lime,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              fc,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.fg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              const Text(
                'Pricing',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 12),
              PgCard(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    InfoRow(
                      label: const Text('Off-peak · Standard hours'),
                      value: Text('${p.price} DH / h'),
                    ),
                    if (p.effectivePeakHours.isNotEmpty)
                      InfoRow(
                        label: Text('Peak · ${formatPeakHoursSummary(p)}'),
                        value: Text('${p.peakPrice} DH / h'),
                      ),
                    InfoRow(
                      label: const Text('Weekends'),
                      value: Text('${p.weekendPrice} DH / h'),
                      isLast: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Available today',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.fg,
                    ),
                  ),
                  GestureDetector(
                    onTap: () =>
                        widget.ctx.nav.push('availability', {'id': widget.id}),
                    child: const Row(
                      children: [
                        Text(
                          'Full calendar',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime,
                          ),
                        ),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 15,
                          color: AppColors.lime,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (todaySlots.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    todayHours.closed
                        ? 'Closed today · ${todayHours.reason}'
                        : 'No more slots today — check tomorrow.',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.muted,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 58,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: todaySlots.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final slot = todaySlots[i];
                      final st = s.slotState(widget.id, slot.date, slot.time);
                      final ok = st == SlotState.available;
                      return GestureDetector(
                        onTap: ok
                            ? () => widget.ctx.nav.push('availability', {
                                  'id': widget.id,
                                  'time': slot.time,
                                  'date': slot.date,
                                })
                            : null,
                        child: Container(
                          width: 78,
                          decoration: BoxDecoration(
                            color: ok
                                ? AppColors.surface
                                : Colors.white.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: ok ? AppColors.line : Colors.transparent,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                slot.nextDay ? '${slot.time} +1d' : slot.time,
                                style: TextStyle(
                                  fontSize: slot.nextDay ? 12.5 : 14,
                                  fontWeight: FontWeight.w600,
                                  color: ok
                                      ? AppColors.fg
                                      : AppColors.muted.withValues(alpha: 0.5),
                                  decoration: ok
                                      ? null
                                      : TextDecoration.lineThrough,
                                ),
                              ),
                              Text(
                                ok
                                    ? '${hourlyPrice(p, slot.date, slot.time)} DH'
                                    : st == SlotState.blocked
                                        ? 'Closed'
                                        : 'Booked',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: ok
                                      ? AppColors.muted
                                      : AppColors.muted.withValues(alpha: 0.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Ratings & reviews',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.fg,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openReviewsSheet(context, s, p),
                    child: Row(
                      children: [
                        Text(
                          reviewTotal > 0
                              ? 'See all ($reviewTotal)'
                              : 'See reviews',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime,
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: 15,
                          color: AppColors.lime,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PgCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Column(
                      children: [
                        Text(
                          avgRating > 0 ? avgRating.toStringAsFixed(1) : '–',
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                        Rating(value: avgRating),
                        const SizedBox(height: 4),
                        Text(
                          '$reviewTotal ${reviewTotal == 1 ? 'review' : 'reviews'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        children: [
                          for (final d in dist)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 12,
                                    child: Text(
                                      '${d.s}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: PgProgress(
                                      value: d.pct,
                                      height: 6,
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
              const SizedBox(height: 12),
              if (reviewsLoading && list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.lime,
                    ),
                  ),
                )
              else if (list.isNotEmpty) ...[
                for (final r in list.take(3)) ...[
                  ReviewItem(r: r),
                  const SizedBox(height: 10),
                ],
                PgButton(
                  variant: PgButtonVariant.outline,
                  full: true,
                  icon: LucideIcons.messageSquare,
                  onPressed: () => _openReviewsSheet(context, s, p),
                  child: Text(
                    'View all ${list.length} ${list.length == 1 ? 'review' : 'reviews'}',
                  ),
                ),
              ] else
                PgButton(
                  variant: PgButtonVariant.outline,
                  full: true,
                  icon: LucideIcons.star,
                  onPressed: () => _openReviewsSheet(context, s, p),
                  child: Text(
                    reviewTotal > 0
                        ? 'Load $reviewTotal ${reviewTotal == 1 ? 'review' : 'reviews'}'
                        : 'No reviews yet · View details',
                  ),
                ),
              const SizedBox(height: 28),
              const Text(
                'Location',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: MapTilerMapView(
                  height: 164,
                  centerLat: p.resolvedLat,
                  centerLng: p.resolvedLng,
                  zoom: 14.2,
                  showControls: false,
                  markers: [
                    MapTilerMarker(
                      id: p.id,
                      lat: p.resolvedLat,
                      lng: p.resolvedLng,
                      isPin: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.address,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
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
                    const SizedBox(width: 12),
                    PgButton(
                      size: PgButtonSize.sm,
                      variant: PgButtonVariant.secondary,
                      icon: LucideIcons.navigation,
                      onPressed: () => unawaited(openDirections(p, s)),
                      child: const Text('Directions'),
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

  Widget _fact(IconData icon, String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: AppColors.lime),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.fg,
            ),
          ),
        ],
      ),
    );
  }
}

class ReviewItem extends StatelessWidget {
  const ReviewItem({super.key, required this.r, this.action});

  final Review r;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return PgCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: r.author, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.author,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    Text(
                      timeAgo(r.at),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  for (int i = 1; i <= 5; i++)
                    Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: i <= r.rating
                          ? AppColors.lime
                          : Colors.white.withValues(alpha: 0.15),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            r.text,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.fg.withValues(alpha: 0.8),
            ),
          ),
          if (r.reply != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Response from venue',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.lime,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    r.reply!,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.fg.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ],
          ?action,
        ],
      ),
    );
  }
}

class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({
    super.key,
    required this.id,
    required this.ctx,
    this.initTime,
    this.initDate,
  });

  final String id;
  final PlayerCtx ctx;
  final String? initTime;
  final String? initDate;

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  late String _date;
  String? _selectedSlotDate;
  String _duration = '60';
  String? _time;

  @override
  void initState() {
    super.initState();
    _date = widget.initDate ?? dayKey(0);
    _time = widget.initTime;
    _selectedSlotDate = widget.initTime != null ? _date : null;
  }

  /// Returns the consecutive second-hour `(date, time)` covered by a 2h booking.
  ({String date, String time})? _nextHourOf(String slotDate, String slotTime) {
    final h = hourOf(slotTime) + 1;
    if (h >= 24) {
      return (date: addDays(slotDate, 1), time: '00:00');
    }
    return (date: slotDate, time: '${h.toString().padLeft(2, '0')}:00');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = s.pitchById(widget.id);
    final dur = int.parse(_duration);
    final is2h = dur == 120;
    final hrs = s.dayHours(widget.id, _date);
    final isDay24h = !hrs.closed && hrs.open == 0 && hrs.close == 1440;
    final tomorrowDate = addDays(_date, 1);
    final tomorrowHrs = s.dayHours(widget.id, tomorrowDate);
    final includeAfterMidnight =
        _date == dayKey(0) &&
        isDay24h &&
        !tomorrowHrs.closed &&
        tomorrowHrs.open == 0;

    final effectiveDate = _selectedSlotDate ?? _date;
    final secondHour =
        (is2h && _time != null) ? _nextHourOf(effectiveDate, _time!) : null;

    ({String date, String t, SlotVisual v, int price, bool afterMidnight})
        buildEntry(String slotDate, String t, {required bool afterMidnight}) {
      final st = s.slotState(widget.id, slotDate, t);
      final price = bookingTotalPrice(p, slotDate, t, dur);
      final isSelectedStart = _time == t && effectiveDate == slotDate;
      final isSelectedSecond = secondHour != null &&
          secondHour.date == slotDate &&
          secondHour.time == t;
      SlotVisual v;
      if (st == SlotState.closed) {
        v = SlotVisual.unavailable;
      } else if (st == SlotState.booked || st == SlotState.pending) {
        v = SlotVisual.booked;
      } else if (st == SlotState.blocked) {
        v = SlotVisual.blocked;
      } else if (isSelectedStart) {
        v = is2h ? SlotVisual.selected2h : SlotVisual.selected;
      } else if (isSelectedSecond) {
        v = SlotVisual.selected2hNext;
      } else if (!s.canBook(widget.id, slotDate, t, dur)) {
        v = SlotVisual.unavailable;
      } else if (isPeak(p, slotDate, t)) {
        v = SlotVisual.peak;
      } else {
        v = SlotVisual.available;
      }
      return (
        date: slotDate,
        t: t,
        v: v,
        price: price,
        afterMidnight: afterMidnight,
      );
    }

    final states = <({
      String date,
      String t,
      SlotVisual v,
      int price,
      bool afterMidnight,
    })>[
      for (final t in s
          .slotsFor(widget.id, _date)
          .where((t) => s.slotState(widget.id, _date, t) != SlotState.past))
        buildEntry(_date, t, afterMidnight: false),
      if (includeAfterMidnight)
        for (final t in s
            .slotsFor(widget.id, tomorrowDate)
            .where((t) => hourOf(t) < 6))
          buildEntry(tomorrowDate, t, afterMidnight: true),
    ];

    final valid = _time != null &&
        states.any(
          (e) =>
              e.date == effectiveDate &&
              e.t == _time &&
              (e.v == SlotVisual.selected || e.v == SlotVisual.selected2h),
        );
    final total =
        valid ? bookingTotalPrice(p, effectiveDate, _time!, dur) : 0;
    final anyFree = states.any(
      (e) =>
          e.v == SlotVisual.available ||
          e.v == SlotVisual.peak ||
          e.v == SlotVisual.selected ||
          e.v == SlotVisual.selected2h,
    );
    const periods = [
      ('Late night (00:00–05:00)', 0, 6),
      ('Morning (06:00–11:00)', 6, 12),
      ('Afternoon (12:00–16:00)', 12, 17),
      ('Evening (17:00–23:00)', 17, 24),
    ];
    final afterMidnightGroup =
        states.where((e) => e.afterMidnight).toList();

    void nextDay() {
      final nxt = addDays(_date, 1);
      final maxD = dayKey(13);
      setState(() {
        _date = nxt.compareTo(maxD) > 0 ? maxD : nxt;
        _selectedSlotDate = null;
        _time = null;
      });
    }

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          valid
                              ? '${relDay(effectiveDate)} · $_time–${endTime(_time!, dur)}'
                              : 'Select a time slot',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      if (valid && is2h) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.sky.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.sky.withValues(alpha: 0.5),
                            ),
                          ),
                          child: const Text(
                            '2h',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.sky,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    valid ? fmtDH(total) : '—',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: valid && is2h ? AppColors.sky : AppColors.fg,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PgButton(
                full: true,
                size: PgButtonSize.lg,
                onPressed: valid
                    ? () => widget.ctx.nav.push('checkout', {
                          'id': widget.id,
                          'date': effectiveDate,
                          'time': _time!,
                          'duration': dur,
                          'price': total,
                        })
                    : null,
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
      children: [
        TopBar(
          title: const Text('Choose date & time'),
          subtitle: '${p.name} · ${p.format.label}',
          onBack: widget.ctx.nav.pop,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                fmtDate(_date, monthYear: true),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const Text(
                'Next 14 days',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        DateStrip(
          value: _date,
          onChanged: (d) => setState(() {
            _date = d;
            _selectedSlotDate = null;
            _time = null;
          }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Duration',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.fg,
                    ),
                  ),
                  Text(
                    is2h
                        ? 'Reserves 2 consecutive hours'
                        : 'Standard 1-hour match',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: is2h ? AppColors.sky : AppColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _duration = '60';
                        _selectedSlotDate = null;
                        _time = null;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 46,
                        decoration: BoxDecoration(
                          color: !is2h
                              ? AppColors.lime.withValues(alpha: 0.16)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: !is2h ? AppColors.lime : AppColors.line,
                            width: !is2h ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              LucideIcons.clock,
                              size: 16,
                              color: !is2h ? AppColors.lime : AppColors.muted,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '1h',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: !is2h ? AppColors.lime : AppColors.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _duration = '120';
                        _selectedSlotDate = null;
                        _time = null;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 46,
                        decoration: BoxDecoration(
                          color: is2h
                              ? AppColors.sky.withValues(alpha: 0.18)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: is2h ? AppColors.sky : AppColors.line,
                            width: is2h ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              LucideIcons.timer,
                              size: 16,
                              color: is2h ? AppColors.sky : AppColors.muted,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '2h',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: is2h ? AppColors.sky : AppColors.fg,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: is2h
                                    ? AppColors.sky
                                    : Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '2× slots',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: is2h ? AppColors.ink : AppColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Kick-off time',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hrs.closed
                          ? 'Closed'
                          : isDay24h
                              ? 'Open 24/7 (00:00 – 24:00)'
                              : 'Open ${fromMin(hrs.open)} – ${fromMin(hrs.close)}',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _legend(AppColors.surface, 'Available', border: AppColors.line),
                  _legend(
                    AppColors.warn.withValues(alpha: 0.2),
                    'Peak',
                    border: AppColors.warn.withValues(alpha: 0.4),
                  ),
                  _legend(
                    is2h ? AppColors.sky : AppColors.lime,
                    is2h ? 'Selected (2h)' : 'Selected',
                  ),
                  _legend(Colors.white.withValues(alpha: 0.1), 'Booked'),
                  _legend(
                    Colors.white.withValues(alpha: 0.04),
                    'Closed',
                    border: AppColors.line,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (hrs.closed)
                PgCard(
                  child: EmptyState(
                    icon: LucideIcons.calendarDays,
                    title: 'Venue closed',
                    body:
                        '${p.name} is closed on ${relDay(_date).toLowerCase()} · ${hrs.reason}.',
                    action: 'Next day',
                    onAction: nextDay,
                  ),
                )
              else if (anyFree)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final period in periods)
                      () {
                        final group = states
                            .where(
                              (e) =>
                                  !e.afterMidnight &&
                                  hourOf(e.t) >= period.$2 &&
                                  hourOf(e.t) < period.$3,
                            )
                            .toList();
                        if (group.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                period.$1.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.8,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              GridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 3,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 1.55,
                                children: [
                                  for (final item in group)
                                    SlotChip(
                                      time: item.t,
                                      price: item.price,
                                      state: item.v,
                                      subtitleOverride:
                                          item.v == SlotVisual.selected2h
                                              ? '2h · ${fmtDH(item.price)}'
                                              : null,
                                      onTap: () => setState(() {
                                        _selectedSlotDate = item.date;
                                        _time = item.t;
                                      }),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }(),
                    if (afterMidnightGroup.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AFTER MIDNIGHT (${fmtDateShort(tomorrowDate).toUpperCase()})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.8,
                                color: AppColors.lime,
                              ),
                            ),
                            const SizedBox(height: 8),
                            GridView.count(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisCount: 3,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 1.55,
                              children: [
                                for (final item in afterMidnightGroup)
                                  SlotChip(
                                    time: item.t,
                                    price: item.price,
                                    state: item.v,
                                    subtitleOverride:
                                        item.v == SlotVisual.selected2h
                                            ? '2h · ${fmtDH(item.price)}'
                                            : null,
                                    onTap: () => setState(() {
                                      _selectedSlotDate = item.date;
                                      _time = item.t;
                                    }),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                )
              else
                PgCard(
                  child: EmptyState(
                    icon: LucideIcons.calendarDays,
                    title: 'Fully booked',
                    body:
                        'No ${is2h ? '2-hour' : '1-hour'} slots left on ${relDay(_date).toLowerCase()}. Try the next day.',
                    action: 'Next day',
                    onAction: nextDay,
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      LucideIcons.timer,
                      size: 15,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p.effectivePeakHours.isEmpty
                          ? 'Flat weekday rate (${fmtDH(p.price)}/h) · Weekend rate: ${fmtDH(p.weekendPrice)}/h. Longer bookings need consecutive free slots.'
                          : 'Peak hours (${fmtDH(p.peakPrice)}/h): ${formatPeakHoursSummary(p)} on weekdays · Weekend rate: ${fmtDH(p.weekendPrice)}/h. Longer bookings need consecutive free slots.',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legend(Color bg, String label, {Color? border}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(2),
            border: border != null ? Border.all(color: border) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    );
  }
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.id,
    required this.date,
    required this.time,
    required this.duration,
    required this.price,
    required this.ctx,
  });

  final String id;
  final String date;
  final String time;
  final int duration;
  final int price;
  final PlayerCtx ctx;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late String _name;
  String _pay = 'cash';
  bool _agree = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppStore>().profile;
    _name = p.name;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = s.pitchById(widget.id);
    final hourly = hourlyPrice(p, widget.date, widget.time);

    Future<void> submit() async {
      if (!s.canBook(widget.id, widget.date, widget.time, widget.duration)) {
        s.toast(
          'That slot was just taken — pick another time',
          ToastTone.error,
        );
        widget.ctx.nav.pop();
        return;
      }
      setState(() => _loading = true);
      try {
        final b = await s.createBookingLive(
          pitchId: widget.id,
          date: widget.date,
          time: widget.time,
          duration: widget.duration,
          price: widget.price,
          name: _name.trim(),
        );
        if (!mounted) return;
        widget.ctx.nav.replace('confirmation', {'bookingId': b.id});
      } catch (e) {
        if (!mounted) return;
        setState(() => _loading = false);
        s.toast('Booking failed: $e', ToastTone.error);
      }
    }

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PgButton(
              full: true,
              size: PgButtonSize.lg,
              loading: _loading,
              onPressed: (!_agree || _name.trim().length < 3) ? null : submit,
              child: Text('Confirm booking · ${fmtDH(widget.price)}'),
            ),
            const SizedBox(height: 8),
            const Text(
              'No payment now — pay cash when you arrive.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
      children: [
        TopBar(title: const Text('Checkout'), onBack: widget.ctx.nav.pop),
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
                        width: 88,
                        height: 76,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Tag(
                                tone: TagTone.lime,
                                child: Text(p.format.label),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            p.name,
                            style: const TextStyle(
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
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Booking details',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              PgCard(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    InfoRow(
                      icon: LucideIcons.calendarDays,
                      label: const Text('Date'),
                      value: Text(fmtDate(widget.date)),
                    ),
                    InfoRow(
                      icon: LucideIcons.clock,
                      label: const Text('Time'),
                      value: Text(
                        '${widget.time} – ${endTime(widget.time, widget.duration)}',
                      ),
                    ),
                    InfoRow(
                      icon: LucideIcons.timer,
                      label: const Text('Duration'),
                      value: Text('${widget.duration} minutes'),
                    ),
                    InfoRow(
                      icon: LucideIcons.users,
                      label: const Text('Format'),
                      value: Text('${p.format.label} · ${p.surface}'),
                      isLast: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Player details',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 12),
              Field(
                icon: LucideIcons.user,
                value: _name,
                onChanged: (v) => setState(() => _name = v),
                error: _name.trim().length < 3 ? 'Enter your full name' : null,
                hint: 'Booking updates are sent in-app and via push notifications.',
              ),
              const SizedBox(height: 24),
              const Text(
                'Payment method',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              _PayOption(
                active: _pay == 'cash',
                onTap: () => setState(() => _pay = 'cash'),
                icon: LucideIcons.banknote,
                title: 'Cash at venue',
                body: 'Pay ${fmtDH(widget.price)} at the front desk',
              ),
              const SizedBox(height: 8),
              const _PayOption(
                disabled: true,
                icon: LucideIcons.creditCard,
                title: 'Card payment',
                body: 'Coming soon',
              ),
              const SizedBox(height: 24),
              const Text(
                'Price summary',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              PgCard(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    InfoRow(
                      label: Text(
                        '$hourly DH × ${widget.duration / 60} h${isPeak(p, widget.date, widget.time) ? ' (peak)' : ''}',
                      ),
                      value: Text(fmtDH(widget.price)),
                    ),
                    const InfoRow(
                      label: Text('Booking fee'),
                      value: Text(
                        'Free',
                        style: TextStyle(color: AppColors.lime),
                      ),
                    ),
                    InfoRow(
                      label: const Text(
                        'Total due at venue',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.fg,
                        ),
                      ),
                      value: Text(
                        fmtDH(widget.price),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      isLast: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      LucideIcons.shieldCheck,
                      size: 18,
                      color: AppColors.lime,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Free cancellation up to 6 hours before kick-off. Repeated no-shows may limit future bookings.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => setState(() => _agree = !_agree),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: _agree ? AppColors.lime : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _agree
                              ? AppColors.lime
                              : Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: _agree
                          ? const Icon(
                              LucideIcons.check,
                              size: 14,
                              color: AppColors.ink,
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'I agree to the venue rules and SIR TL3B booking terms.',
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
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

class _PayOption extends StatelessWidget {
  const _PayOption({
    this.active = false,
    this.onTap,
    required this.icon,
    required this.title,
    required this.body,
    this.disabled = false,
  });

  final bool active;
  final VoidCallback? onTap;
  final IconData icon;
  final String title;
  final String body;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: active
                ? AppColors.lime.withValues(alpha: 0.06)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? AppColors.lime : AppColors.line,
            ),
          ),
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
                child: Icon(icon, size: 19, color: AppColors.lime),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    Text(
                      body,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2,
                    color: active
                        ? AppColors.lime
                        : Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: active
                    ? Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.lime,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ConfirmationScreen extends StatelessWidget {
  const ConfirmationScreen({
    super.key,
    required this.bookingId,
    required this.ctx,
    required this.onViewBookings,
  });

  final String bookingId;
  final PlayerCtx ctx;
  final VoidCallback onViewBookings;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final b = s.bookings.where((x) => x.id == bookingId).firstOrNull;
    if (b == null) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          TopBar(title: const Text('Booking'), onBack: onViewBookings),
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
              icon: LucideIcons.calendarCheck,
              title: 'Booking saved',
              body: 'Open your bookings list to view all details.',
            ),
          ),
        ],
      );
    }
    final p = s.pitchById(b.pitchId);
    final confirmed = b.status == BookingStatus.confirmed;

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 32),
          child: Column(
            children: [
              const SuccessMark(),
              const SizedBox(height: 24),
              Text(
                confirmed ? 'BOOKING CONFIRMED' : 'REQUEST SENT',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.9,
                  color: AppColors.lime,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                confirmed ? 'You’re on the pitch!' : 'Almost there!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 290),
                child: Text(
                  confirmed
                      ? '${p.name} confirmed your booking. See you there.'
                      : '${p.name} usually responds within 15 minutes. We’ll notify you as soon as they confirm.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: AppColors.muted,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              PgCard(
                clip: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 96,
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
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.fg,
                                  ),
                                ),
                              ),
                              StatusBadge(status: b.status.key),
                            ],
                          ),
                          Text(
                            '${p.address}, ${p.city}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 16,
                            childAspectRatio: 2.8,
                            children: [
                              _cell('DATE', fmtDate(b.date)),
                              _cell(
                                'TIME',
                                '${b.time} – ${endTime(b.time, b.duration)}',
                              ),
                              _cell('FORMAT', p.format.label),
                              _cell('PAY AT VENUE', fmtDH(b.price)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BOOKING ID',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.8,
                                  color: AppColors.muted,
                                ),
                              ),
                              Text(
                                b.code,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.2,
                                  color: AppColors.lime,
                                ),
                              ),
                            ],
                          ),
                          PgIconButton(
                            icon: LucideIcons.copy,
                            label: 'Copy ID',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: b.code));
                              s.toast('Booking ID copied');
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (b.source == BookingSource.app &&
                  (confirmed || b.status == BookingStatus.pending)) ...[
                const SizedBox(height: 16),
                BookingPassCard(booking: b, compact: true),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: PgButton(
                      variant: PgButtonVariant.secondary,
                      full: true,
                      icon: LucideIcons.navigation,
                      onPressed: () => unawaited(openDirections(p, s)),
                      child: const Text('Directions'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PgButton(
                      variant: PgButtonVariant.secondary,
                      full: true,
                      icon: LucideIcons.calendarPlus,
                      onPressed: () => downloadIcs(b, p, s),
                      child: const Text('Add to calendar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PgButton(
                full: true,
                size: PgButtonSize.lg,
                onPressed: onViewBookings,
                child: const Text('View my bookings'),
              ),
              const SizedBox(height: 4),
              PgButton(
                full: true,
                variant: PgButtonVariant.ghost,
                onPressed: () => ctx.setTab(PlayerTab.home),
                child: const Text('Back to home'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(String label, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.8,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          val,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.fg,
          ),
        ),
      ],
    );
  }
}
