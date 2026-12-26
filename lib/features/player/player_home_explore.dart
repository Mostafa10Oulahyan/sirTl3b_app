import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/env/env.dart';
import '../../core/i18n/app_l10n.dart';
import '../../core/location/location_service.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';

enum PlayerTab { home, explore, bookings, saved, profile }

enum PlayerSort { recommended, price, distance, rating }

class PlayerFilters {
  const PlayerFilters({
    this.q = '',
    this.city = 'All',
    this.maxDistance = 20,
    this.maxPrice = 400,
    this.formats = const [],
    this.minRating = 0,
    required this.date,
    this.time = 'Any',
    this.facilities = const [],
    this.sort = PlayerSort.recommended,
  });

  factory PlayerFilters.defaults() => PlayerFilters(date: dayKey(0));

  final String q;
  final String city;
  final double maxDistance;
  final int maxPrice;
  final List<PitchFormat> formats;
  final double minRating;
  final String date;
  final String time;
  final List<String> facilities;
  final PlayerSort sort;

  PlayerFilters copyWith({
    String? q,
    String? city,
    double? maxDistance,
    int? maxPrice,
    List<PitchFormat>? formats,
    double? minRating,
    String? date,
    String? time,
    List<String>? facilities,
    PlayerSort? sort,
  }) {
    return PlayerFilters(
      q: q ?? this.q,
      city: city ?? this.city,
      maxDistance: maxDistance ?? this.maxDistance,
      maxPrice: maxPrice ?? this.maxPrice,
      formats: formats ?? this.formats,
      minRating: minRating ?? this.minRating,
      date: date ?? this.date,
      time: time ?? this.time,
      facilities: facilities ?? this.facilities,
      sort: sort ?? this.sort,
    );
  }
}

class PlayerCtx {
  const PlayerCtx({
    required this.nav,
    required this.setTab,
    required this.openExplore,
  });

  final NavStack nav;
  final ValueChanged<PlayerTab> setTab;
  final ValueChanged<PlayerFilters?> openExplore;
}

List<Booking> playerBookingsOf(AppStore s) =>
    s.bookings.where((b) => b.customer.id == s.profile.id).toList();

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.ctx, required this.unread});

  final PlayerCtx ctx;
  final int unread;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final mine = playerBookingsOf(s);
    final live =
        s.pitches.where((p) => p.status == PitchStatus.published).toList();
    final nearby = live.where((p) => p.city == s.profile.city).toList();
    final featured = [...live]
      ..sort((a, b) => b.rating.compareTo(a.rating));
    final featuredTop = featured.take(4).toList();

    final upcoming = mine
        .where((b) =>
            (b.status == BookingStatus.pending ||
                b.status == BookingStatus.confirmed) &&
            b.date.compareTo(dayKey(0)) >= 0)
        .toList()
      ..sort((a, b) => '${a.date}${a.time}'.compareTo('${b.date}${b.time}'));
    final next = upcoming.isNotEmpty ? upcoming.first : null;

    final l10n = AppL10n.of(context);
    final h = DateTime.now().hour;
    final greet = h < 12
        ? l10n('home.good_morning')
        : h < 18
            ? l10n('home.good_afternoon')
            : l10n('home.good_evening');
    final firstName = s.profile.name.split(' ').first;

    return Screen(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Avatar(
                name: s.profile.name,
                size: 42,
                imageUrl: s.profile.avatarUrl,
                imageBytes: s.localAvatarBytes,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greet,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _openCitySheet(context, s),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.mapPin,
                            size: 15,
                            color: AppColors.lime,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              s.profile.city.isNotEmpty
                                  ? s.profile.city
                                  : 'Detect location',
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
                            LucideIcons.chevronDown,
                            size: 15,
                            color: AppColors.muted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              PgIconButton(
                icon: LucideIcons.bell,
                label: 'Notifications',
                badge: unread,
                onPressed: () => ctx.nav.push('notifications'),
              ),
            ],
          ),
        ),
        if (s.isLoadingData)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: LinearProgressIndicator(
              color: AppColors.lime,
              backgroundColor: AppColors.surface,
              minHeight: 3,
            ),
          ),
        if (s.dataError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: PgCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.triangleAlert,
                    size: 18,
                    color: AppColors.bad,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.dataError!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PgButton(
                    size: PgButtonSize.sm,
                    variant: PgButtonVariant.secondary,
                    onPressed: s.retrySync,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w600,
                height: 1.05,
                letterSpacing: -0.6,
                color: AppColors.fg,
              ),
              children: [
                TextSpan(text: '$firstName${l10n('home.ready_prefix')}'),
                TextSpan(
                  text: l10n('home.match_word'),
                  style: TextStyle(color: AppColors.lime),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: GestureDetector(
            onTap: () => ctx.openExplore(null),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.search,
                    size: 19,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n('home.search_hint'),
                      style:
                          const TextStyle(fontSize: 15, color: AppColors.muted),
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      LucideIcons.slidersHorizontal,
                      size: 16,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              PgChip(
                icon: LucideIcons.moon,
                onTap: () => ctx.openExplore(
                  PlayerFilters.defaults().copyWith(time: '21:00'),
                ),
                child: Text(l10n('home.tonight')),
              ),
              const SizedBox(width: 8),
              for (final f in formats) ...[
                PgChip(
                  onTap: () => ctx.openExplore(
                    PlayerFilters.defaults().copyWith(formats: [f]),
                  ),
                  child: Text(f.label),
                ),
                const SizedBox(width: 8),
              ],
              PgChip(
                onTap: () => ctx.openExplore(
                  PlayerFilters.defaults().copyWith(maxPrice: 200),
                ),
                child: Text(l10n('home.under_200')),
              ),
              const SizedBox(width: 8),
              PgChip(
                icon: LucideIcons.star,
                onTap: () => ctx.openExplore(
                  PlayerFilters.defaults().copyWith(
                    minRating: 4.5,
                    sort: PlayerSort.rating,
                  ),
                ),
                child: Text(l10n('home.top_rated')),
              ),
            ],
          ),
        ),
        Section(
          title: l10n('home.next_match'),
          action: next != null ? l10n('home.all_bookings') : null,
          onAction: () => ctx.setTab(PlayerTab.bookings),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: next != null
                ? GestureDetector(
                    onTap: () => ctx.nav.push('booking', {'id': next.id}),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.forest, Color(0xFF142319)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.lime.withValues(alpha: 0.2),
                        ),
                      ),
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
                                      '${relDay(next.date).toUpperCase()} · ${next.time}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.6,
                                        color: AppColors.lime,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      s.pitchById(next.pitchId).name,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                    Text(
                                      '${s.pitchById(next.pitchId).area}, ${s.pitchById(next.pitchId).city} · ${next.duration} min',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color:
                                            AppColors.fg.withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              StatusBadge(status: next.status.key),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.only(top: 12),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.1),
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.banknote,
                                        size: 15,
                                        color:
                                            AppColors.fg.withValues(alpha: 0.8),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Pay ${fmtDH(next.price)} at venue',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.fg
                                                .withValues(alpha: 0.8),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  children: [
                                    Text(
                                      l10n('home.details'),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.lime,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      LucideIcons.chevronRight,
                                      size: 15,
                                      color: AppColors.lime,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : PgCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.forest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            LucideIcons.calendarPlus,
                            size: 20,
                            color: AppColors.lime,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n('home.no_upcoming'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                              Text(
                                l10n('home.book_week'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PgButton(
                          size: PgButtonSize.sm,
                          onPressed: () => ctx.openExplore(null),
                          child: Text(l10n('home.book')),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        Section(
          title: l10n('home.featured_pitches'),
          action: l10n('home.see_all'),
          onAction: () => ctx.openExplore(
            PlayerFilters.defaults().copyWith(sort: PlayerSort.rating),
          ),
          child: featuredTop.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: PgCard(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No published pitches yet — venues will appear here as soon as they go live.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < featuredTop.length; i++) ...[
                        PitchCard(
                          variant: PitchCardVariant.feature,
                          pitch: featuredTop[i],
                          slotsLeft: s.availableCount(featuredTop[i].id),
                          onOpen: () => ctx.nav
                              .push('pitch', {'id': featuredTop[i].id}),
                        ),
                        if (i < featuredTop.length - 1)
                          const SizedBox(width: 12),
                      ],
                    ],
                  ),
                ),
        ),
        Section(
          title: s.profile.city.isNotEmpty
              ? '${l10n('home.nearby_in')} ${s.profile.city}'
              : l10n('home.nearby_pitches'),
          action: l10n('home.map'),
          onAction: () => ctx.openExplore(
            PlayerFilters.defaults().copyWith(city: s.profile.city),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: nearby.isNotEmpty
                ? Column(
                    children: [
                      for (int i = 0; i < nearby.length; i++) ...[
                        PitchCard(
                          variant: PitchCardVariant.row,
                          pitch: nearby[i],
                          slotsLeft: s.availableCount(nearby[i].id),
                          onOpen: () =>
                              ctx.nav.push('pitch', {'id': nearby[i].id}),
                        ),
                        if (i < nearby.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  )
                : PgCard(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No pitches in ${s.profile.city} yet — we’re onboarding venues now.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
          ),
        ),
        Section(
          title: l10n('home.popular_locations'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: [
                for (int i = 0; i < 4; i++)
                  GestureDetector(
                    onTap: () => ctx.openExplore(
                      PlayerFilters.defaults().copyWith(city: cities[i]),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            [
                              AppImages.casablanca,
                              AppImages.rabat,
                              AppImages.aerial,
                              AppImages.tangier,
                            ][i],
                            fit: BoxFit.cover,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.8),
                                  Colors.black.withValues(alpha: 0.1),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cities[i],
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Builder(
                                  builder: (_) {
                                    final cityCount = live
                                        .where((p) =>
                                            p.city.toLowerCase() ==
                                            cities[i].toLowerCase())
                                        .length;
                                    return Text(
                                      cityCount == 0
                                          ? 'Explore pitches'
                                          : '$cityCount ${cityCount == 1 ? 'pitch' : 'pitches'}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.fg
                                            .withValues(alpha: 0.7),
                                      ),
                                    );
                                  },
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
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
          child: PgCard(
            onTap: () {
              if (s.canAccessRole(Role.owner)) {
                s.go(Role.owner, 'dashboard');
              } else {
                showWorkspaceSwitcherSheet(context);
              }
            },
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
                    LucideIcons.building2,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n('home.own_pitch'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.fg,
                        ),
                      ),
                      Text(
                        l10n('home.own_pitch_sub'),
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
      ],
    );
  }

  void _openCitySheet(BuildContext context, AppStore s) {
    showPgSheet(
      context: context,
      title: 'Choose your city',
      builder: (sheetCtx) => Column(
        children: [
          for (final c in cities)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () {
                  unawaited(s.savePlayerProfile(s.profile.copyWith(city: c)));
                  Navigator.of(sheetCtx).pop();
                },
                child: Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: c == s.profile.city
                        ? AppColors.lime.withValues(alpha: 0.06)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: c == s.profile.city
                          ? AppColors.lime
                          : AppColors.line,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.mapPin,
                            size: 18,
                            color: AppColors.lime,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            c,
                            style: const TextStyle(
                              fontSize: 15,
                              color: AppColors.fg,
                            ),
                          ),
                        ],
                      ),
                      if (c == s.profile.city)
                        const Icon(
                          LucideIcons.circleCheck,
                          size: 19,
                          color: AppColors.lime,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          PgButton(
            variant: PgButtonVariant.outline,
            full: true,
            icon: LucideIcons.navigation,
            onPressed: () async {
              Navigator.of(sheetCtx).pop();
              s.toast('Detecting your local city…', ToastTone.info);
              final detected = await LocationService.detectCurrentLocation();
              if (detected != null && detected.error == null) {
                await s.setUserLocation(
                  lat: detected.lat,
                  lng: detected.lng,
                  city: detected.city,
                );
                s.toast(
                  detected.hasCity
                      ? 'Location set to ${detected.city}'
                      : 'GPS location updated',
                );
              } else {
                s.toast(
                  detected?.error ?? 'Unable to detect your location.',
                  ToastTone.error,
                );
              }
            },
            child: const Text('Use my current location'),
          ),
        ],
      ),
    );
  }
}

class ExploreTab extends StatefulWidget {
  const ExploreTab({
    super.key,
    required this.ctx,
    required this.filters,
    required this.setFilters,
  });

  final PlayerCtx ctx;
  final PlayerFilters filters;
  final ValueChanged<PlayerFilters> setFilters;

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  String _view = 'list';
  String? _selectedId;
  final MapTilerMapController _mapController = MapTilerMapController();

  @override
  void dispose() {
    _mapController.detach();
    super.dispose();
  }

  List<Pitch> _apply(AppStore s, PlayerFilters x) {
    return s.pitches
        .where((p) => p.status == PitchStatus.published)
        .where((p) =>
            x.q.isEmpty ||
            '${p.name} ${p.area} ${p.city}'
                .toLowerCase()
                .contains(x.q.toLowerCase()))
        .where((p) => x.city == 'All' || p.city == x.city)
        .where((p) =>
            p.distance <= x.maxDistance &&
            p.price <= x.maxPrice &&
            p.rating >= x.minRating)
        .where((p) => x.formats.isEmpty || x.formats.contains(p.format))
        .where(
            (p) => x.facilities.every((fc) => p.facilities.contains(fc)))
        .where((p) =>
            x.time == 'Any' ||
            s.slotState(p.id, x.date, x.time) == SlotState.available)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final f = widget.filters;
    final results = _apply(s, f)
      ..sort((a, b) => switch (f.sort) {
            PlayerSort.price => a.price.compareTo(b.price),
            PlayerSort.distance => a.distance.compareTo(b.distance),
            PlayerSort.rating => b.rating.compareTo(a.rating),
            PlayerSort.recommended => (b.rating * 10 - b.distance)
                .compareTo(a.rating * 10 - a.distance),
          });

    final activeCount = (f.city != 'All' ? 1 : 0) +
        (f.maxDistance < 20 ? 1 : 0) +
        (f.maxPrice < 400 ? 1 : 0) +
        f.formats.length +
        (f.minRating > 0 ? 1 : 0) +
        (f.time != 'Any' ? 1 : 0) +
        f.facilities.length;

    Pitch? sel;
    for (final p in results) {
      if (p.id == _selectedId) {
        sel = p;
        break;
      }
    }

    final depsKey =
        '${f.city}-${f.maxDistance}-${f.maxPrice}-${f.formats.length}-${f.minRating}-${f.date}-${f.time}-${f.facilities.length}-${f.sort.name}';

    return Screen(
      scrollable: _view == 'list',
      children: [
        PageTitle(
          eyebrow: '${results.length} pitches · ${relDay(f.date)}',
          title: AppL10n.of(context)('explore.title'),
          right: SizedBox(
            width: 130,
            child: Segmented<String>(
              value: _view,
              onChanged: (v) => setState(() => _view = v),
              options: const [
                SegmentedOption(
                  value: 'list',
                  label: Icon(LucideIcons.list, size: 16),
                ),
                SegmentedOption(
                  value: 'map',
                  label: Icon(LucideIcons.map, size: 16),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Field(
                  icon: LucideIcons.search,
                  placeholder: AppL10n.of(context)('explore.search_placeholder'),
                  value: f.q,
                  onChanged: (v) => widget.setFilters(f.copyWith(q: v)),
                ),
              ),
              const SizedBox(width: 8),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: () => _openFilterSheet(context, s),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.line),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        LucideIcons.slidersHorizontal,
                        size: 19,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  if (activeCount > 0)
                    Positioned(
                      right: -6,
                      top: -6,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.ink, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$activeCount',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final c in ['All', ...cities]) ...[
                PgChip(
                  active: f.city == c,
                  onTap: () => widget.setFilters(f.copyWith(city: c)),
                  child: Text(c),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        if (_view == 'list')
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 30,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Text(
                            'Sort',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                      for (final sortOpt in PlayerSort.values)
                        GestureDetector(
                          onTap: () =>
                              widget.setFilters(f.copyWith(sort: sortOpt)),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: f.sort == sortOpt
                                  ? Colors.white.withValues(alpha: 0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              sortOpt == PlayerSort.price
                                  ? 'Lowest price'
                                  : sortOpt.name[0].toUpperCase() +
                                      sortOpt.name.substring(1),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: f.sort == sortOpt
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: f.sort == sortOpt
                                    ? AppColors.fg
                                    : AppColors.muted,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FakeLoadBuilder(
                  depsKey: depsKey,
                  durationMs: 420,
                  builder: (_, loading) {
                    if (loading) {
                      return Column(
                        children: const [
                          PitchSkeleton(),
                          SizedBox(height: 12),
                          PitchSkeleton(),
                          SizedBox(height: 12),
                          PitchSkeleton(),
                        ],
                      );
                    }
                    if (results.isEmpty) {
                      return EmptyState(
                        icon: LucideIcons.search,
                        title: 'No pitches match',
                        body:
                            'Try widening your distance, price or time filters.',
                        action: 'Reset filters',
                        onAction: () =>
                            widget.setFilters(PlayerFilters.defaults()),
                      );
                    }
                    return Column(
                      children: [
                        for (int i = 0; i < results.length; i++) ...[
                          PitchCard(
                            pitch: results[i],
                            slotsLeft: s.availableCount(results[i].id, f.date),
                            onOpen: () => widget.ctx.nav
                                .push('pitch', {'id': results[i].id}),
                          ),
                          if (i < results.length - 1)
                            const SizedBox(height: 12),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          )
        else
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: MapTilerMapView(
                        centerLat: sel?.resolvedLat ??
                            s.userLat ??
                            (results.isNotEmpty
                                ? results.first.resolvedLat
                                : Env.defaultMapLat),
                        centerLng: sel?.resolvedLng ??
                            s.userLng ??
                            (results.isNotEmpty
                                ? results.first.resolvedLng
                                : Env.defaultMapLng),
                        zoom: sel != null ? 13.5 : 11.8,
                        controller: _mapController,
                        markers: [
                          for (final p in results)
                            MapTilerMarker(
                              id: p.id,
                              lat: p.resolvedLat,
                              lng: p.resolvedLng,
                              label: '${p.price} DH',
                              selected: _selectedId == p.id,
                            ),
                        ],
                        onMarkerTap: (id) => setState(() => _selectedId = id),
                        onLocationResult: (ok, lat, lng, err) {
                          if (!mounted) return;
                          if (ok && lat != null && lng != null) {
                            unawaited(() async {
                              final geo =
                                  await LocationService.reverseGeocodeCity(
                                lat: lat,
                                lng: lng,
                              );
                              await s.setUserLocation(
                                lat: lat,
                                lng: lng,
                                city: geo.city,
                              );
                              if (!mounted) return;
                              s.toast(
                                geo.city != null && geo.city!.isNotEmpty
                                    ? 'Centered on ${geo.city}'
                                    : 'Centered on your current location',
                                ToastTone.info,
                              );
                            }());
                          } else if (err != null && err.isNotEmpty) {
                            s.toast(err, ToastTone.info);
                          }
                        },
                      ),
                    ),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ink.withValues(alpha: 0.90),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.lime.withValues(alpha: 0.28),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.lime,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '${results.length} ${results.length == 1 ? 'pitch' : 'pitches'} in view',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: GestureDetector(
                        onTap: () => _mapController.requestUserLocation(),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.ink.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.lime.withValues(alpha: 0.28),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            LucideIcons.navigation,
                            size: 18,
                            color: AppColors.lime,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.14),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: sel != null
                            ? MapPitchPreviewCard(
                                key: ValueKey(sel.id),
                                pitch: sel,
                                slotsLeft: s.availableCount(sel.id, f.date),
                                onOpen: () => widget.ctx.nav
                                    .push('pitch', {'id': sel!.id}),
                                onClose: () =>
                                    setState(() => _selectedId = null),
                              )
                            : Center(
                                key: const ValueKey('map-hint'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.ink.withValues(alpha: 0.88),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: AppColors.line),
                                  ),
                                  child: const Text(
                                    'Tap a price marker to preview a pitch',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                              ),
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

  void _openFilterSheet(BuildContext context, AppStore s) {
    var draft = widget.filters;
    showPgSheet(
      context: context,
      title: 'Filters',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSheetState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FilterGroup(
              title: 'City',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in ['All', ...cities])
                    PgChip(
                      active: draft.city == c,
                      onTap: () =>
                          setSheetState(() => draft = draft.copyWith(city: c)),
                      child: Text(c),
                    ),
                ],
              ),
            ),
            _FilterGroup(
              title: 'Date & time',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DateStrip(
                    value: draft.date,
                    days: 7,
                    onChanged: (d) =>
                        setSheetState(() => draft = draft.copyWith(date: d)),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in [
                        'Any',
                        '18:00',
                        '19:00',
                        '20:00',
                        '21:00',
                        '22:00',
                      ])
                        PgChip(
                          active: draft.time == t,
                          onTap: () => setSheetState(
                            () => draft = draft.copyWith(time: t),
                          ),
                          child: Text(t),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            _FilterGroup(
              title: 'Distance',
              value: 'Up to ${draft.maxDistance.round()} km',
              child: Slider(
                min: 1,
                max: 20,
                activeColor: AppColors.lime,
                value: draft.maxDistance,
                onChanged: (v) => setSheetState(
                  () => draft = draft.copyWith(maxDistance: v),
                ),
              ),
            ),
            _FilterGroup(
              title: 'Price per hour',
              value: 'Up to ${draft.maxPrice} DH',
              child: Slider(
                min: 150,
                max: 400,
                divisions: 25,
                activeColor: AppColors.lime,
                value: draft.maxPrice.toDouble(),
                onChanged: (v) => setSheetState(
                  () => draft = draft.copyWith(maxPrice: v.round()),
                ),
              ),
            ),
            _FilterGroup(
              title: 'Pitch format',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final fm in formats)
                    PgChip(
                      active: draft.formats.contains(fm),
                      onTap: () => setSheetState(() {
                        final list = draft.formats.contains(fm)
                            ? draft.formats.where((x) => x != fm).toList()
                            : [...draft.formats, fm];
                        draft = draft.copyWith(formats: list);
                      }),
                      child: Text(fm.label),
                    ),
                ],
              ),
            ),
            _FilterGroup(
              title: 'Rating',
              child: Wrap(
                spacing: 8,
                children: [
                  for (final r in [0.0, 4.0, 4.5])
                    PgChip(
                      icon: r > 0 ? LucideIcons.star : null,
                      active: draft.minRating == r,
                      onTap: () => setSheetState(
                        () => draft = draft.copyWith(minRating: r),
                      ),
                      child: Text(r > 0 ? '$r+' : 'Any'),
                    ),
                ],
              ),
            ),
            _FilterGroup(
              title: 'Facilities',
              isLast: true,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final fc in facilities)
                    PgChip(
                      icon: facilityIcon[fc],
                      active: draft.facilities.contains(fc),
                      onTap: () => setSheetState(() {
                        final list = draft.facilities.contains(fc)
                            ? draft.facilities.where((x) => x != fc).toList()
                            : [...draft.facilities, fc];
                        draft = draft.copyWith(facilities: list);
                      }),
                      child: Text(fc),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                PgButton(
                  variant: PgButtonVariant.secondary,
                  onPressed: () =>
                      setSheetState(() => draft = PlayerFilters.defaults()),
                  child: const Text('Reset'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PgButton(
                    full: true,
                    onPressed: () {
                      widget.setFilters(draft);
                      Navigator.of(sheetCtx).pop();
                    },
                    child: Text('Show ${_apply(s, draft).length} pitches'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterGroup extends StatelessWidget {
  const _FilterGroup({
    required this.title,
    this.value,
    required this.child,
    this.isLast = false,
  });

  final String title;
  final String? value;
  final Widget child;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              if (value != null)
                Text(
                  value!,
                  style: const TextStyle(fontSize: 14, color: AppColors.lime),
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
