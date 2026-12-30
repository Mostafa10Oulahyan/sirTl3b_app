import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/i18n/app_l10n.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';
import 'player_booking_flow.dart';
import 'player_bookings_notices.dart';
import 'player_gate.dart';
import 'player_home_explore.dart';
import 'player_profile.dart';
import 'player_profile_setup.dart';

class PlayerApp extends StatelessWidget {
  const PlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final gate = context.select<AppStore, ({bool authed, bool profileDone})>(
      (s) => (
        authed: s.flags.playerAuthed,
        profileDone: s.flags.playerProfileCompleted,
      ),
    );
    if (!gate.authed) return const PlayerGate();
    if (!gate.profileDone) return const PlayerProfileSetupScreen();
    return const _PlayerMain();
  }
}

class _PlayerMain extends StatefulWidget {
  const _PlayerMain();

  @override
  State<_PlayerMain> createState() => _PlayerMainState();
}

class _PlayerMainState extends State<_PlayerMain> {
  PlayerTab _tab = PlayerTab.home;
  BookingTab _bookingsTab = BookingTab.all;
  PlayerFilters _filters = PlayerFilters.defaults();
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

  void _setTab(PlayerTab t) {
    setState(() => _tab = t);
    _nav.reset('root');
  }

  void _openExplore(PlayerFilters? f) {
    setState(() {
      _filters = f ?? PlayerFilters.defaults();
      _tab = PlayerTab.explore;
    });
    _nav.reset('root');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final r = store.navRequest;
    if (r != null && r.role == Role.player && !handledNav.contains(r.n)) {
      handledNav.add(r.n);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (r.target == 'bookings') {
          setState(() {
            _bookingsTab = BookingTab.pending;
            _tab = PlayerTab.bookings;
          });
          _nav.reset('root');
        } else {
          for (final t in PlayerTab.values) {
            if (t.name == r.target) {
              _setTab(t);
              break;
            }
          }
        }
      });
    }

    final ctx = PlayerCtx(
      nav: _nav,
      setTab: _setTab,
      openExplore: _openExplore,
    );

    final isPlayerOnly = !store.canAccessRole(Role.owner) &&
        !store.canAccessRole(Role.staff);
    final unread = store.notices
        .where(
          (n) => (isPlayerOnly || n.audience == NoticeAudience.player) && !n.read,
        )
        .length;
    final pendingCount = store.bookings
        .where((b) =>
            b.customer.id == store.profile.id &&
            b.status == BookingStatus.pending)
        .length;

    final top = _nav.top;
    final p = top.params;

    Widget content;
    if (top.name != 'root') {
      final key = ValueKey('${_nav.depth}-${top.name}');
      content = switch (top.name) {
        'pitch' => PitchDetailsScreen(
            key: key,
            id: p['id'] as String,
            ctx: ctx,
          ),
        'availability' => AvailabilityScreen(
            key: key,
            id: p['id'] as String,
            initTime: p['time'] as String?,
            initDate: p['date'] as String?,
            ctx: ctx,
          ),
        'checkout' => CheckoutScreen(
            key: key,
            id: p['id'] as String,
            date: p['date'] as String,
            time: p['time'] as String,
            duration: p['duration'] as int,
            price: p['price'] as int,
            ctx: ctx,
          ),
        'confirmation' => ConfirmationScreen(
            key: key,
            bookingId: p['bookingId'] as String,
            ctx: ctx,
            onViewBookings: () {
              setState(() => _bookingsTab = BookingTab.pending);
              _setTab(PlayerTab.bookings);
            },
          ),
        'booking' => BookingDetailsScreen(
            key: key,
            id: p['id'] as String,
            ctx: ctx,
          ),
        'notifications' => NotificationsScreen(key: key, ctx: ctx),
        'review' => WriteReviewScreen(
            key: key,
            bookingId: p['bookingId'] as String,
            ctx: ctx,
          ),
        'journey' => JourneyScreen(key: key, ctx: ctx),
        'achievements' => AchievementsScreen(key: key, ctx: ctx),
        'settings' => PlayerSettingsScreen(key: key, ctx: ctx),
        'editProfile' => EditProfileScreen(key: key, ctx: ctx),
        _ => const SizedBox.shrink(),
      };
    } else {
      final tabView = switch (_tab) {
        PlayerTab.home => HomeTab(ctx: ctx, unread: unread),
        PlayerTab.explore => ExploreTab(
            ctx: ctx,
            filters: _filters,
            setFilters: (f) => setState(() => _filters = f),
          ),
        PlayerTab.bookings => MyBookingsTab(
            ctx: ctx,
            tab: _bookingsTab,
            setTab: (t) => setState(() => _bookingsTab = t),
          ),
        PlayerTab.saved => FavoritesTab(ctx: ctx),
        PlayerTab.profile => ProfileTab(ctx: ctx),
      };

      final l10n = AppL10n.of(context);
      content = Column(
        children: [
          Expanded(child: tabView),
          PgTabBar<PlayerTab>(
            value: _tab,
            onChanged: _setTab,
            items: [
              PgTabItem(
                value: PlayerTab.home,
                label: l10n('nav.home'),
                icon: LucideIcons.house,
              ),
              PgTabItem(
                value: PlayerTab.explore,
                label: l10n('nav.explore'),
                icon: LucideIcons.compass,
              ),
              PgTabItem(
                value: PlayerTab.bookings,
                label: l10n('nav.bookings'),
                icon: LucideIcons.calendarDays,
                badge: pendingCount,
              ),
              PgTabItem(
                value: PlayerTab.saved,
                label: l10n('nav.saved'),
                icon: LucideIcons.heart,
              ),
              PgTabItem(
                value: PlayerTab.profile,
                label: l10n('nav.profile'),
                icon: LucideIcons.user,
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
