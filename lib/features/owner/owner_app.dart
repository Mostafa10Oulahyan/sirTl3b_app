import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/i18n/app_l10n.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';
import '../player/player_bookings_notices.dart';
import '../venue/venue_widgets.dart';
import 'owner_calendar.dart';
import 'owner_call_settings.dart';
import 'owner_dashboard.dart';
import 'owner_more.dart';
import 'owner_onboarding.dart';
import 'owner_pitches.dart';

class OwnerApp extends StatelessWidget {
  const OwnerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    if (!s.canAccessRole(Role.owner)) {
      return ColoredBox(
        color: AppColors.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmptyState(
                  icon: LucideIcons.building2,
                  title: 'Owner workspace required',
                  body:
                      'You need an active owner membership to manage a venue workspace.',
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
    return s.flags.ownerOnboarded ? const _OwnerMain() : const OwnerOnboarding();
  }
}

class _OwnerMain extends StatefulWidget {
  const _OwnerMain();

  @override
  State<_OwnerMain> createState() => _OwnerMainState();
}

class _OwnerMainState extends State<_OwnerMain> {
  OwnerTab _tab = OwnerTab.dashboard;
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

  void _setTab(OwnerTab t) {
    setState(() => _tab = t);
    _nav.reset('root');
  }

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;

    final r = s.navRequest;
    if (r != null && r.role == Role.owner && !handledNav.contains(r.n)) {
      handledNav.add(r.n);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (r.target == 'addPitch') {
          setState(() => _tab = OwnerTab.pitches);
          _nav.reset('root');
          _nav.push('pitchForm');
        } else {
          for (final t in OwnerTab.values) {
            if (t.name == r.target) {
              _setTab(t);
              break;
            }
          }
        }
      });
    }

    final pending = v.venueBookings
            .where((b) => b.status == BookingStatus.pending)
            .length +
        s.venueDisputes.where((d) => d.status == DisputeStatus.open).length;
    final top = _nav.top;
    final p = top.params;
    void openBooking(String id) => _nav.push('booking', {'id': id});

    Widget content;
    if (top.name != 'root') {
      final key = ValueKey('${_nav.depth}-${top.name}');
      content = switch (top.name) {
        'booking' => VenueBookingDetails(
            key: key,
            id: p['id'] as String,
            actor: Role.owner,
            onBack: _nav.pop,
          ),
        'walkin' => WalkInForm(
            key: key,
            actor: Role.owner,
            onBack: _nav.pop,
            onOpenBooking: (id) => _nav.replace('booking', {'id': id}),
            initPitchId: p['pitchId'] as String?,
            initDate: p['date'] as String?,
            initTime: p['time'] as String?,
          ),
        'customers' => CustomersScreen(
            key: key,
            onBack: _nav.pop,
            onOpenBooking: openBooking,
          ),
        'staff' => StaffManagementScreen(key: key, nav: _nav),
        'callSettings' => OwnerCallSettingsScreen(key: key, nav: _nav),
        'pricing' => PricingScreen(key: key, nav: _nav),
        'availability' => AvailabilityMgmtScreen(
            key: key,
            nav: _nav,
            goCalendar: () => _setTab(OwnerTab.calendar),
          ),
        'reviews' => ReviewsMgmtScreen(key: key, nav: _nav),
        'analytics' => AnalyticsScreen(key: key, nav: _nav),
        'subscription' => SubscriptionScreen(key: key, nav: _nav),
        'plans' => ChangePlanScreen(key: key, nav: _nav),
        'notifications' => Screen(
            key: key,
            animate: ScreenAnimation.pushIn,
            children: [
              TopBar(
                title: const Text('Notifications'),
                onBack: _nav.pop,
                right: PgButton(
                  size: PgButtonSize.sm,
                  variant: PgButtonVariant.ghost,
                  onPressed: () => s.markRead(NoticeAudience.owner),
                  child: const Text('Mark all read'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: NoticeList(
                  audience: NoticeAudience.owner,
                  onOpen: (n) {
                    if (n.bookingId != null) openBooking(n.bookingId!);
                  },
                ),
              ),
            ],
          ),
        'settings' => BusinessSettingsScreen(key: key, nav: _nav),
        'pitchForm' => PitchFormScreen(
            key: key,
            id: p['id'] as String?,
            nav: _nav,
          ),
        _ => const SizedBox.shrink(),
      };
    } else {
      final body = switch (_tab) {
        OwnerTab.dashboard => DashboardTab(nav: _nav, setTab: _setTab),
        OwnerTab.calendar => OwnerCalendarTab(nav: _nav),
        OwnerTab.requests => RequestsTab(nav: _nav),
        OwnerTab.pitches => PitchesTab(nav: _nav),
        OwnerTab.more => MoreTab(nav: _nav),
      };

      final l10n = AppL10n.of(context);
      content = Column(
        children: [
          Expanded(child: body),
          PgTabBar<OwnerTab>(
            value: _tab,
            onChanged: _setTab,
            items: [
              PgTabItem(
                value: OwnerTab.dashboard,
                label: l10n('nav.home'),
                icon: LucideIcons.layoutDashboard,
              ),
              PgTabItem(
                value: OwnerTab.calendar,
                label: l10n('nav.calendar'),
                icon: LucideIcons.calendarDays,
              ),
              PgTabItem(
                value: OwnerTab.requests,
                label: l10n('nav.requests'),
                icon: LucideIcons.inbox,
                badge: pending,
              ),
              PgTabItem(
                value: OwnerTab.pitches,
                label: l10n('nav.pitches'),
                icon: LucideIcons.building2,
              ),
              PgTabItem(
                value: OwnerTab.more,
                label: l10n('nav.more'),
                icon: LucideIcons.settings,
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
