import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';
import 'admin_pages_main.dart';
import 'admin_pages_ops.dart';
import 'admin_widgets.dart';

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    if (!s.isPlatformAdmin) {
      return Scaffold(
        backgroundColor: AppColors.ink,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmptyState(
                  icon: LucideIcons.shieldAlert,
                  title: 'Administrator access denied',
                  body:
                      'Super Admin access is verified strictly through server-side platform_admins authorization.',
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
    return const _AdminShell();
  }
}

class _AdminShell extends StatefulWidget {
  const _AdminShell();

  @override
  State<_AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<_AdminShell> {
  AdminPage _page = AdminPage.overview;
  String _tenantId = 't1';
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _go(AdminPage p) {
    setState(() => _page = p);
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _openTenant(String id) {
    setState(() {
      _tenantId = id;
      _page = AdminPage.tenant;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final r = s.navRequest;
    if (r != null && r.role == Role.admin && !handledNav.contains(r.n)) {
      handledNav.add(r.n);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final item in adminNavItems) {
          if (item.id.name == r.target) {
            setState(() => _page = item.id);
            break;
          }
        }
      });
    }

    final pendingMod =
        s.pitches.where((p) => p.status == PitchStatus.pending).length +
            s.reviews.where((r) => r.flagged).length;

    final title = _page == AdminPage.tenant
        ? 'Tenant details'
        : adminNavItems.firstWhere((n) => n.id == _page).label;

    final wide = MediaQuery.of(context).size.width >= 900;

    Widget buildSidebar() {
      return Container(
        width: 248,
        color: AppColors.ink,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                alignment: Alignment.centerLeft,
                child: const Logo(size: 26),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  children: [
                    for (final item in adminNavItems)
                      () {
                        final active = _page == item.id ||
                            (_page == AdminPage.tenant &&
                                item.id == AdminPage.tenants);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: InkWell(
                            onTap: () => _go(item.id),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 40,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.forest
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    item.icon,
                                    size: 18,
                                    color: active
                                        ? AppColors.lime
                                        : AppColors.muted,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: active
                                            ? AppColors.lime
                                            : AppColors.muted,
                                      ),
                                    ),
                                  ),
                                  if (item.id == AdminPage.moderation &&
                                      pendingMod > 0)
                                    Container(
                                      constraints: const BoxConstraints(
                                        minWidth: 20,
                                        minHeight: 20,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.lime,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '$pendingMod',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }(),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: Row(
                  children: [
                    Avatar(
                      name: s.profile.name,
                      size: 34,
                      tone: AvatarTone.lime,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.profile.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          const Text(
                            'Super Admin',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        LucideIcons.arrowLeftRight,
                        size: 17,
                        color: AppColors.muted,
                      ),
                      tooltip: 'Switch workspace',
                      onPressed: () => showWorkspaceSwitcherSheet(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final pageBody = switch (_page) {
      AdminPage.overview => OverviewPage(go: _go, openTenant: _openTenant),
      AdminPage.tenants => TenantsPage(openTenant: _openTenant),
      AdminPage.tenant => TenantDetailPage(
          id: _tenantId,
          back: () => _go(AdminPage.tenants),
        ),
      AdminPage.plans => const PlansAdminPage(),
      AdminPage.moderation => const ModerationPage(),
      AdminPage.users => const UsersPage(),
      AdminPage.bookings => const BookingsPage(),
      AdminPage.finances => const FinancesPage(),
      AdminPage.settings => const PlatformSettingsPage(),
    };

    final mainContent = Column(
      children: [
        Container(
          height: 64,
          padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 16),
          decoration: const BoxDecoration(
            color: Color(0xFF0C110D),
            border: Border(bottom: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              if (!wide) ...[
                IconButton(
                  icon: const Icon(LucideIcons.menu, size: 22),
                  onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                    color: AppColors.fg,
                  ),
                ),
              ),
              if (wide) ...[
                Container(
                  width: 260,
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        LucideIcons.search,
                        size: 16,
                        color: AppColors.muted,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          style: TextStyle(fontSize: 13, color: AppColors.fg),
                          decoration: InputDecoration(
                            hintText: 'Search tenants, bookings, users…',
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Stack(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.line),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      LucideIcons.bell,
                      size: 17,
                      color: AppColors.fg,
                    ),
                  ),
                  if (pendingMod > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.lime,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 32 : 16),
            child: pageBody,
          ),
        ),
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF0C110D),
      drawer: wide ? null : Drawer(child: buildSidebar()),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      border: Border(right: BorderSide(color: AppColors.line)),
                    ),
                    child: buildSidebar(),
                  ),
                  Expanded(child: mainContent),
                ],
              )
            : mainContent,
      ),
    );
  }
}
