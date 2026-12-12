import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';
import 'admin_pages_main.dart';
import 'admin_pages_ops.dart';
import 'admin_widgets.dart';

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.switcher});
  final Widget switcher;

  @override
  Widget build(BuildContext context) {
    final authed = context.select<AppStore, bool>((s) => s.flags.adminAuthed);
    return authed
        ? _AdminShell(switcher: switcher)
        : _AdminLogin(switcher: switcher);
  }
}

class _AdminLogin extends StatefulWidget {
  const _AdminLogin({required this.switcher});
  final Widget switcher;

  @override
  State<_AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<_AdminLogin> {
  bool _loading = false;
  String _code = '';
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final wide = MediaQuery.of(context).size.width >= 900;

    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!wide)
                const Padding(
                  padding: EdgeInsets.only(bottom: 32),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Logo(size: 28),
                  ),
                ),
              const Text(
                'Admin sign in',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Restricted to SIR TL3B staff.',
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
              const SizedBox(height: 32),
              const Field(
                label: 'Work email',
                icon: LucideIcons.mail,
                value: 'salma.k@sirtl3b.ma',
              ),
              const SizedBox(height: 16),
              const Field(
                label: 'Password',
                icon: LucideIcons.lock,
                obscureText: true,
                value: '••••••••••',
              ),
              const SizedBox(height: 16),
              Field(
                label: '2FA code',
                icon: LucideIcons.shieldCheck,
                placeholder: '6-digit code from your authenticator',
                value: _code,
                maxLength: 6,
                keyboardType: TextInputType.number,
                hint: 'Demo: any 6 digits',
                onChanged: (v) => setState(
                  () => _code = v.replaceAll(RegExp(r'\D'), ''),
                ),
              ),
              const SizedBox(height: 20),
              PgButton(
                full: true,
                size: PgButtonSize.lg,
                loading: _loading,
                onPressed: () {
                  setState(() => _loading = true);
                  _timer = Timer(const Duration(milliseconds: 800), () {
                    if (!mounted) return;
                    s.setFlag(adminAuthed: true);
                    s.toast('Signed in as Super Admin');
                  });
                },
                child: const Text('Sign in securely'),
              ),
              const SizedBox(height: 32),
              Center(child: widget.switcher),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(AppImages.aerial, fit: BoxFit.cover),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                AppColors.ink.withValues(alpha: 0.9),
                                AppColors.ink.withValues(alpha: 0.6),
                                AppColors.forest.withValues(alpha: 0.7),
                              ],
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.all(48),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Logo(size: 30),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CONTROL CENTER',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 2.2,
                                      color: AppColors.lime,
                                    ),
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'Morocco’s football infrastructure, in one view.',
                                    style: TextStyle(
                                      fontSize: 42,
                                      fontWeight: FontWeight.w600,
                                      height: 1.05,
                                      letterSpacing: -0.8,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  SizedBox(height: 16),
                                  Text(
                                    '48 venues · 12,480 players · 5 cities',
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: AppColors.muted,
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
                  Expanded(child: form),
                ],
              )
            : form,
      ),
    );
  }
}

class _AdminShell extends StatefulWidget {
  const _AdminShell({required this.switcher});
  final Widget switcher;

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
                    const Avatar(
                      name: 'Salma Kabbaj',
                      size: 34,
                      tone: AvatarTone.lime,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Salma Kabbaj',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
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
                        LucideIcons.logOut,
                        size: 17,
                        color: AppColors.muted,
                      ),
                      onPressed: () => s.setFlag(adminAuthed: false),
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
              if (wide) ...[
                const SizedBox(width: 12),
                widget.switcher,
              ],
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 32 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pageBody,
                if (!wide) ...[
                  const SizedBox(height: 32),
                  Center(child: widget.switcher),
                ],
              ],
            ),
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
