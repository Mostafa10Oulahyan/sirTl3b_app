import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'core/env/env.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/tokens.dart';
import 'data/models.dart';
import 'features/admin/admin_app.dart';
import 'features/design_system/design_system_screen.dart';
import 'features/owner/owner_app.dart';
import 'features/player/player_app.dart';
import 'features/staff/staff_app.dart';
import 'state/app_store.dart';
import 'widgets/ui.dart';

class PlaygroundApp extends StatelessWidget {
  const PlaygroundApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Env.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const AppShell(),
    );
  }
}

class _WorkspaceMeta {
  const _WorkspaceMeta(this.role, this.label, this.desc, this.icon);
  final Role role;
  final String label;
  final String desc;
  final IconData icon;
}

const _workspaces = [
  _WorkspaceMeta(
    Role.player,
    'Player',
    'Discover, book & play',
    LucideIcons.user,
  ),
  _WorkspaceMeta(
    Role.owner,
    'Pitch Owner',
    'Run the business',
    LucideIcons.building2,
  ),
  _WorkspaceMeta(
    Role.staff,
    'Staff',
    'Daily operations',
    LucideIcons.userCog,
  ),
  _WorkspaceMeta(
    Role.admin,
    'Super Admin',
    'Platform control',
    LucideIcons.layoutDashboard,
  ),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _system = false;

  void _pick(AppStore s, Role r) {
    setState(() => _system = false);
    s.setRole(r);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();

    if (_system) {
      return DesignSystemScreen(
        onClose: () => setState(() => _system = false),
      );
    }

    final compactSwitcher = Env.showRoleSwitcher
        ? _CompactSwitcher(
            role: s.role,
            onPick: (r) => _pick(s, r),
            onSystem: () => setState(() => _system = true),
          )
        : const SizedBox.shrink();

    if (s.role == Role.admin) {
      return Stack(
        children: [
          AdminApp(switcher: compactSwitcher),
          const Toaster(),
        ],
      );
    }

    final Widget app = switch (s.role) {
      Role.player => const PlayerApp(),
      Role.owner => const OwnerApp(),
      Role.staff => const StaffApp(),
      Role.admin => AdminApp(switcher: compactSwitcher),
    };

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (Env.showRoleSwitcher)
              Container(
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.bg,
                  border: Border(bottom: BorderSide(color: AppColors.line)),
                ),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final w in _workspaces)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _RolePill(
                            label: w.label,
                            active: s.role == w.role,
                            onTap: () => _pick(s, w.role),
                          ),
                        ),
                      ),
                    Center(
                      child: _RolePill(
                        label: 'Design system',
                        active: false,
                        onTap: () => setState(() => _system = true),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  app,
                  const Toaster(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? AppColors.lime : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? AppColors.ink : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

class _CompactSwitcher extends StatelessWidget {
  const _CompactSwitcher({
    required this.role,
    required this.onPick,
    required this.onSystem,
  });

  final Role role;
  final ValueChanged<Role> onPick;
  final VoidCallback onSystem;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 640;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final w in _workspaces)
            GestureDetector(
              onTap: () => onPick(w.role),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: role == w.role ? AppColors.lime : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      w.icon,
                      size: 14,
                      color: role == w.role ? AppColors.ink : AppColors.muted,
                    ),
                    if (!narrow) ...[
                      const SizedBox(width: 6),
                      Text(
                        w.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color:
                              role == w.role ? AppColors.ink : AppColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          GestureDetector(
            onTap: onSystem,
            child: const SizedBox(
              width: 32,
              height: 32,
              child: Icon(
                LucideIcons.palette,
                size: 15,
                color: AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
