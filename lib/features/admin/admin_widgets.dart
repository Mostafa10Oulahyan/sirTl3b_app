import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';

enum AdminPage {
  overview,
  tenants,
  tenant,
  plans,
  moderation,
  users,
  bookings,
  finances,
  settings,
}

class AdminNavItem {
  const AdminNavItem(this.id, this.label, this.icon);
  final AdminPage id;
  final String label;
  final IconData icon;
}

const List<AdminNavItem> adminNavItems = [
  AdminNavItem(AdminPage.overview, 'Overview', LucideIcons.layoutDashboard),
  AdminNavItem(AdminPage.tenants, 'Tenants', LucideIcons.building2),
  AdminNavItem(AdminPage.plans, 'Subscriptions', LucideIcons.layers),
  AdminNavItem(AdminPage.moderation, 'Moderation', LucideIcons.shieldCheck),
  AdminNavItem(AdminPage.users, 'Users', LucideIcons.users),
  AdminNavItem(AdminPage.bookings, 'Bookings', LucideIcons.calendarDays),
  AdminNavItem(AdminPage.finances, 'Finances', LucideIcons.wallet),
  AdminNavItem(AdminPage.settings, 'Settings', LucideIcons.settings),
];

const Map<PlanId, Color> planColor = {
  PlanId.starter: Color(0xFF8C9A8E),
  PlanId.pro: Color(0xFFB8F36B),
  PlanId.business: Color(0xFF4CAF75),
};

int computeMrr(AppStore s) {
  return 9560 +
      s.tenants
          .where((t) => t.status != TenantStatus.suspended)
          .fold<int>(0, (a, t) => a + planById(t.plan).monthly);
}

class AdminPanel extends StatelessWidget {
  const AdminPanel({
    super.key,
    this.title,
    this.sub,
    this.action,
    required this.child,
    this.pad = true,
  });

  final String? title;
  final String? sub;
  final Widget? action;
  final Widget child;
  final bool pad;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title!,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: AppColors.fg,
                          ),
                        ),
                        if (sub != null)
                          Text(
                            sub!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (action != null) action!,
                ],
              ),
            ),
          Padding(
            padding: pad ? const EdgeInsets.all(20) : EdgeInsets.zero,
            child: child,
          ),
        ],
      ),
    );
  }
}

class AdminKpi extends StatelessWidget {
  const AdminKpi({
    super.key,
    required this.label,
    required this.value,
    this.delta,
    required this.icon,
  });

  final String label;
  final String value;
  final String? delta;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.muted,
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.forest,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 16, color: AppColors.lime),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              color: AppColors.fg,
            ),
          ),
          if (delta != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  LucideIcons.trendingUp,
                  size: 13,
                  color: AppColors.lime,
                ),
                const SizedBox(width: 4),
                Text(
                  delta!,
                  style: const TextStyle(fontSize: 12, color: AppColors.lime),
                ),
                const SizedBox(width: 4),
                const Text(
                  'vs last month',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class AdminTable extends StatelessWidget {
  const AdminTable({
    super.key,
    required this.headers,
    required this.flexes,
    required this.rows,
    this.minWidth = 760,
  });

  final List<String> headers;
  final List<int> flexes;
  final List<Widget> rows;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: minWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                children: [
                  for (int i = 0; i < headers.length; i++)
                    Expanded(
                      flex: flexes[i],
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: i < headers.length - 1 ? 12 : 0,
                        ),
                        child: Text(
                          headers[i].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.8,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ...rows,
          ],
        ),
      ),
    );
  }
}

class AdminTableRow extends StatelessWidget {
  const AdminTableRow({
    super.key,
    required this.flexes,
    required this.cells,
    this.onTap,
    this.isLast = false,
  });

  final List<int> flexes;
  final List<Widget> cells;
  final VoidCallback? onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
      child: Row(
        children: [
          for (int i = 0; i < cells.length; i++)
            Expanded(
              flex: flexes[i],
              child: Padding(
                padding: EdgeInsets.only(
                  right: i < cells.length - 1 ? 12 : 0,
                ),
                child: DefaultTextStyle(
                  style: const TextStyle(fontSize: 14, color: AppColors.fg),
                  child: cells[i],
                ),
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}
