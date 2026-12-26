import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';
import 'admin_widgets.dart';

class OverviewPage extends StatefulWidget {
  const OverviewPage({
    super.key,
    required this.go,
    required this.openTenant,
  });

  final ValueChanged<AdminPage> go;
  final ValueChanged<String> openTenant;

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  String _metric = 'bookings';
  String _range = '30d';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final mrr = computeMrr(s);
    final pendingPitches =
        s.pitches.where((p) => p.status == PitchStatus.pending).toList();
    final now = DateTime.now();
    final months = [
      for (int i = 0; i < 12; i++)
        DateFormat('MMM').format(DateTime(now.year, now.month - 11 + i, 1)),
    ];
    final series = _metric == 'bookings'
        ? <double>[
            for (int i = 0; i < 12; i++)
              () {
                final m = DateTime(now.year, now.month - 11 + i, 1);
                return s.bookings
                    .where((b) {
                      final dt = fromKey(b.date);
                      return dt.year == m.year && dt.month == m.month;
                    })
                    .length
                    .toDouble();
              }(),
          ]
        : <double>[
            for (int i = 0; i < 11; i++) 0,
            mrr.toDouble(),
          ];

    final dist = [
      for (final p in PlanId.values)
        (
          p: p,
          n: s.tenants.where((t) => t.plan == p).length,
        ),
    ];
    final totalDist = dist.fold<int>(0, (a, d) => a + d.n);
    final recentTenants = [...s.tenants]
      ..sort((a, b) => b.registered.compareTo(a.registered));
    final uniquePlayers = s.bookings
        .map((b) => b.customer.id)
        .where((id) => id.isNotEmpty)
        .toSet()
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, ${s.profile.name.split(' ').first}',
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                const Text(
                  'Platform overview',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: AppColors.fg,
                  ),
                ),
              ],
            ),
            SizedBox(
              width: 240,
              child: Segmented<String>(
                value: _range,
                onChanged: (v) => setState(() => _range = v),
                options: const [
                  SegmentedOption(value: '7d', label: Text('7 days')),
                  SegmentedOption(value: '30d', label: Text('30 days')),
                  SegmentedOption(value: '12m', label: Text('12 months')),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (_, c) {
            final cols = c.maxWidth >= 1100
                ? 3
                : c.maxWidth >= 600
                    ? 2
                    : 1;
            final kpis = [
              AdminKpi(
                label: 'Total tenants',
                value: '${s.tenants.length}',
                delta: 'Live',
                icon: LucideIcons.building2,
              ),
              AdminKpi(
                label: 'Total pitches',
                value: '${s.pitches.length}',
                delta: 'Live',
                icon: LucideIcons.store,
              ),
              AdminKpi(
                label: 'Active players',
                value: NumberFormat('#,##0').format(uniquePlayers),
                delta: 'Live',
                icon: LucideIcons.users,
              ),
              AdminKpi(
                label: 'Total bookings',
                value: NumberFormat('#,##0').format(s.bookings.length),
                delta: 'Live',
                icon: LucideIcons.calendarDays,
              ),
              AdminKpi(
                label: 'MRR',
                value: fmtDH(mrr),
                delta: 'Live',
                icon: LucideIcons.wallet,
              ),
              AdminKpi(
                label: 'Active subscriptions',
                value:
                    '${s.tenants.where((t) => t.status == TenantStatus.active).length}',
                delta: 'Live',
                icon: LucideIcons.creditCard,
              ),
            ];
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: cols,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: cols == 1 ? 2.5 : 1.75,
              children: kpis,
            );
          },
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Growth',
          sub: 'Last 12 months',
          action: SizedBox(
            width: 190,
            child: Segmented<String>(
              value: _metric,
              onChanged: (v) => setState(() => _metric = v),
              options: const [
                SegmentedOption(value: 'bookings', label: Text('Bookings')),
                SegmentedOption(value: 'mrr', label: Text('MRR')),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _metric == 'bookings'
                        ? NumberFormat('#,##0').format(series.last.round())
                        : fmtDH(series.last),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Database total',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (series.every((v) => v <= 0))
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'Insufficient historical records to plot a 12-month growth curve yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                )
              else
                LineChart(values: series, labels: months, height: 220),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Plan distribution',
          sub: '$totalDist tenants',
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 150,
                    height: 150,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        DonutChart(
                          size: 150,
                          parts: [
                            for (final d in dist)
                              DonutPart(
                                value: d.n.toDouble(),
                                color: planColor[d.p]!,
                              ),
                          ],
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$totalDist',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            const Text(
                              'tenants',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      children: [
                        for (final d in dist)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: planColor[d.p],
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    planById(d.p).name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${d.n}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.fg,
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
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.only(top: 20),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: Column(
                  children: [
                    for (final row in const [
                      ('Casablanca', 38),
                      ('Rabat', 22),
                      ('Marrakech', 18),
                      ('Tangier', 14),
                      ('Tetouan', 8),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 96,
                              child: Text(
                                row.$1,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                            Expanded(
                              child: PgProgress(
                                value: row.$2 * 2.4,
                                height: 6,
                              ),
                            ),
                            SizedBox(
                              width: 36,
                              child: Text(
                                '${row.$2}%',
                                textAlign: TextAlign.right,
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
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Recent tenants',
          pad: false,
          action: PgButton(
            size: PgButtonSize.sm,
            variant: PgButtonVariant.ghost,
            iconRight: LucideIcons.arrowUpRight,
            onPressed: () => widget.go(AdminPage.tenants),
            child: const Text('View all'),
          ),
          child: AdminTable(
            headers: const ['Tenant', 'City', 'Plan', 'Registered', 'Status'],
            flexes: const [20, 10, 10, 12, 10],
            rows: [
              for (int i = 0; i < recentTenants.take(5).length; i++)
                () {
                  final t = recentTenants[i];
                  return AdminTableRow(
                    flexes: const [20, 10, 10, 12, 10],
                    isLast: i == 4,
                    onTap: () => widget.openTenant(t.id),
                    cells: [
                      Row(
                        children: [
                          Avatar(name: t.name, size: 32),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  t.owner,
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
                        ],
                      ),
                      Text(
                        t.city,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Text(planById(t.plan).name),
                      Text(
                        DateFormat('d MMM y')
                            .format(DateTime.parse(t.registered)),
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(status: t.status.name),
                      ),
                    ],
                  );
                }(),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Moderation queue',
          action: PgButton(
            size: PgButtonSize.sm,
            variant: PgButtonVariant.ghost,
            iconRight: LucideIcons.arrowUpRight,
            onPressed: () => widget.go(AdminPage.moderation),
            child: const Text('Open'),
          ),
          child: pendingPitches.isNotEmpty
              ? Column(
                  children: [
                    for (final p in pendingPitches)
                      InkWell(
                        onTap: () => widget.go(AdminPage.moderation),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: PitchPhoto(
                                  source: p.images.firstOrNull,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                    Text(
                                      '${p.city} · submitted ${p.submittedAt != null ? timeAgo(p.submittedAt!) : 'recently'}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const StatusBadge(status: 'review'),
                            ],
                          ),
                        ),
                      ),
                  ],
                )
              : const Text(
                  'No pitches awaiting review.',
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Live activity',
          child: Column(
            children: [
              for (final a in s.activity.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: switch (a.role) {
                            'player' => AppColors.warn,
                            'owner' => AppColors.lime,
                            'staff' => AppColors.sky,
                            'admin' => AppColors.fg,
                            _ => AppColors.muted,
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.text,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.fg,
                              ),
                            ),
                            Text(
                              timeAgo(a.at),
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
            ],
          ),
        ),
      ],
    );
  }
}

class TenantsPage extends StatefulWidget {
  const TenantsPage({super.key, required this.openTenant});
  final ValueChanged<String> openTenant;

  @override
  State<TenantsPage> createState() => _TenantsPageState();
}

class _TenantsPageState extends State<TenantsPage> {
  String _q = '';
  String _status = 'all';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final list = s.tenants
        .where((t) =>
            (_status == 'all' || t.status.name == _status) &&
            '${t.name} ${t.owner} ${t.city}'
                .toLowerCase()
                .contains(_q.toLowerCase()))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 300,
              child: Field(
                icon: LucideIcons.search,
                placeholder: 'Search by tenant, owner or city',
                value: _q,
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final st in const ['all', 'active', 'trial', 'suspended'])
                  PgChip(
                    active: _status == st,
                    onTap: () => setState(() => _status = st),
                    child: Text(
                      '${st[0].toUpperCase()}${st.substring(1)} ${st == 'all' ? s.tenants.length : s.tenants.where((t) => t.status.name == st).length}',
                    ),
                  ),
              ],
            ),
            PgButton(
              size: PgButtonSize.sm,
              icon: LucideIcons.plus,
              onPressed: () => s.toast(
                'Invite link copied — share with the venue owner',
                ToastTone.info,
              ),
              child: const Text('Invite tenant'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        AdminPanel(
          pad: false,
          child: list.isNotEmpty
              ? AdminTable(
                  minWidth: 880,
                  headers: const [
                    'Tenant',
                    'City',
                    'Plan',
                    'Pitches',
                    'Bookings',
                    'Registered',
                    'Status',
                    '',
                  ],
                  flexes: const [22, 10, 10, 8, 10, 10, 10, 12],
                  rows: [
                    for (int i = 0; i < list.length; i++)
                      () {
                        final t = list[i];
                        return AdminTableRow(
                          flexes: const [22, 10, 10, 8, 10, 10, 10, 12],
                          isLast: i == list.length - 1,
                          onTap: () => widget.openTenant(t.id),
                          cells: [
                            Row(
                              children: [
                                Avatar(name: t.name, size: 34),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        t.owner,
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
                              ],
                            ),
                            Text(
                              t.city,
                              style: const TextStyle(color: AppColors.muted),
                            ),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: planColor[t.plan],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(planById(t.plan).name),
                              ],
                            ),
                            Text('${t.pitches}'),
                            Text(NumberFormat('#,##0').format(t.bookings)),
                            Text(
                              DateFormat('d MMM yy')
                                  .format(DateTime.parse(t.registered)),
                              style: const TextStyle(color: AppColors.muted),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: StatusBadge(status: t.status.name),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    LucideIcons.eye,
                                    size: 16,
                                    color: AppColors.muted,
                                  ),
                                  onPressed: () => widget.openTenant(t.id),
                                ),
                                if (t.status == TenantStatus.suspended)
                                  IconButton(
                                    icon: const Icon(
                                      LucideIcons.circleCheck,
                                      size: 16,
                                      color: AppColors.lime,
                                    ),
                                    onPressed: () {
                                      s.setTenantStatus(
                                        t.id,
                                        TenantStatus.active,
                                      );
                                      s.toast('${t.name} reactivated');
                                    },
                                  )
                                else
                                  IconButton(
                                    icon: const Icon(
                                      LucideIcons.ban,
                                      size: 16,
                                      color: AppColors.muted,
                                    ),
                                    onPressed: () => showPgDialog(
                                      context: context,
                                      title: 'Suspend ${t.name}?',
                                      body:
                                          'Their pitches will be hidden from the marketplace and staff will lose access until reactivated.',
                                      confirmLabel: 'Suspend tenant',
                                      tone: PgButtonVariant.danger,
                                      onConfirm: () {
                                        s.setTenantStatus(
                                          t.id,
                                          TenantStatus.suspended,
                                        );
                                        s.toast(
                                          '${t.name} suspended',
                                          ToastTone.info,
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                      }(),
                  ],
                )
              : const EmptyState(
                  icon: LucideIcons.search,
                  title: 'No tenants found',
                  body: 'Try a different search or status filter.',
                ),
        ),
      ],
    );
  }
}

class TenantDetailPage extends StatefulWidget {
  const TenantDetailPage({super.key, required this.id, required this.back});
  final String id;
  final VoidCallback back;

  @override
  State<TenantDetailPage> createState() => _TenantDetailPageState();
}

class _TenantDetailPageState extends State<TenantDetailPage> {
  String _tab = 'overview';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final t = s.tenants.firstWhere((x) => x.id == widget.id);
    final tp = s.pitches.where((p) => p.tenantId == widget.id).toList();
    final ids = tp.map((p) => p.id).toSet();
    final tb = s.bookings.where((b) => ids.contains(b.pitchId)).toList()
      ..sort((a, b) => '${b.date}${b.time}'.compareTo('${a.date}${a.time}'));

    final ts = widget.id == 't1'
        ? s.staff
        : [
            StaffMember(
              id: 'x1',
              name: '${t.owner.split(' ').first}’s manager',
              email: 'manager@${t.email.split('@').last}',
              role: StaffRole.manager,
              status: StaffStatus.active,
              permissions: const {},
            ),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: widget.back,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.chevronLeft, size: 16, color: AppColors.muted),
              SizedBox(width: 4),
              Text(
                'All tenants',
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PgCard(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Avatar(name: t.name, size: 60, tone: AvatarTone.lime),
              SizedBox(
                width: 240,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            t.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        StatusBadge(status: t.status.name),
                      ],
                    ),
                    Text(
                      '${t.owner} · ${t.city} · Since ${DateFormat('MMMM y').format(DateTime.parse(t.registered))}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 180,
                child: PgSelect(
                  value:
                      '${planById(t.plan).name} · ${planById(t.plan).monthly} DH',
                  options: [
                    for (final p in plansList) '${p.name} · ${p.monthly} DH',
                  ],
                  onChanged: (val) {
                    final matched = plansList.firstWhere(
                      (p) => '${p.name} · ${p.monthly} DH' == val,
                    );
                    s.setTenantPlan(t.id, matched.id);
                    s.toast('Plan changed to ${matched.name}');
                  },
                ),
              ),
              if (t.status == TenantStatus.suspended)
                PgButton(
                  icon: LucideIcons.circleCheck,
                  onPressed: () {
                    s.setTenantStatus(t.id, TenantStatus.active);
                    s.toast('Tenant reactivated');
                  },
                  child: const Text('Activate'),
                )
              else
                PgButton(
                  variant: PgButtonVariant.danger,
                  icon: LucideIcons.ban,
                  onPressed: () => showPgDialog(
                    context: context,
                    title: 'Suspend ${t.name}?',
                    body: 'Listings will be hidden and staff access paused.',
                    confirmLabel: 'Suspend',
                    tone: PgButtonVariant.danger,
                    onConfirm: () {
                      s.setTenantStatus(t.id, TenantStatus.suspended);
                      s.toast('Tenant suspended', ToastTone.info);
                    },
                  ),
                  child: const Text('Suspend'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                for (final x in const [
                  'overview',
                  'pitches',
                  'staff',
                  'bookings',
                  'subscription',
                ])
                  GestureDetector(
                    onTap: () => setState(() => _tab = x),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            width: 2,
                            color: _tab == x
                                ? AppColors.lime
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      child: Text(
                        x[0].toUpperCase() + x.substring(1),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _tab == x ? AppColors.fg : AppColors.muted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (_tab == 'overview') ...[
          AdminPanel(
            title: 'Owner',
            child: Column(
              children: [
                _iconLine(LucideIcons.users, t.owner),
                const SizedBox(height: 10),
                _iconLine(LucideIcons.mail, t.email),
                const SizedBox(height: 10),
                _iconLine(LucideIcons.globe, '${t.city}, Morocco'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: [
              AdminKpi(
                label: 'Pitches',
                value: '${tp.isNotEmpty ? tp.length : t.pitches}',
                icon: LucideIcons.store,
              ),
              AdminKpi(
                label: 'Lifetime bookings',
                value: NumberFormat('#,##0').format(t.bookings + tb.length),
                icon: LucideIcons.calendarDays,
              ),
              AdminKpi(
                label: 'Staff',
                value: '${ts.length}',
                icon: LucideIcons.users,
              ),
              AdminKpi(
                label: 'Subscription',
                value: '${planById(t.plan).monthly} DH/mo',
                icon: LucideIcons.creditCard,
              ),
            ],
          ),
        ],
        if (_tab == 'pitches')
          tp.isNotEmpty
              ? Column(
                  children: [
                    for (final p in tp) ...[
                      PgCard(
                        clip: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PitchPhoto(
                              source: p.images.firstOrNull,
                              height: 144,
                              fit: BoxFit.cover,
                            ),
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16,
                                          color: AppColors.fg,
                                        ),
                                      ),
                                      StatusBadge(
                                        status: p.status == PitchStatus.pending
                                            ? 'review'
                                            : p.status.name,
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${p.format.label} · ${p.area}, ${p.city}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Rating(
                                        value: p.rating,
                                        count: p.reviewCount,
                                      ),
                                      Text(
                                        '${p.price}–${p.weekendPrice} DH/h',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: AppColors.fg,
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
                      const SizedBox(height: 12),
                    ],
                  ],
                )
              : const Text(
                  'No pitches.',
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
        if (_tab == 'staff')
          AdminPanel(
            pad: false,
            child: AdminTable(
              minWidth: 640,
              headers: const ['Name', 'Role', 'Email', 'Status'],
              flexes: const [20, 10, 14, 10],
              rows: [
                for (int i = 0; i < ts.length; i++)
                  AdminTableRow(
                    flexes: const [20, 10, 14, 10],
                    isLast: i == ts.length - 1,
                    cells: [
                      Row(
                        children: [
                          Avatar(name: ts[i].name, size: 30),
                          const SizedBox(width: 10),
                          Expanded(child: Text(ts[i].name)),
                        ],
                      ),
                      Text(ts[i].role.label),
                      Text(
                        ts[i].email,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(status: ts[i].status.name),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        if (_tab == 'bookings')
          AdminPanel(
            pad: false,
            child: tb.isNotEmpty
                ? AdminTable(
                    headers: const [
                      'ID',
                      'Player',
                      'Pitch',
                      'When',
                      'Amount',
                      'Status',
                    ],
                    flexes: const [10, 15, 14, 12, 8, 10],
                    rows: [
                      for (int i = 0; i < tb.length; i++)
                        AdminTableRow(
                          flexes: const [10, 15, 14, 12, 8, 10],
                          isLast: i == tb.length - 1,
                          cells: [
                            Text(
                              tb[i].code,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: AppColors.lime,
                              ),
                            ),
                            Text(tb[i].customer.name),
                            Text(
                              s.pitchById(tb[i].pitchId).name,
                              style: const TextStyle(color: AppColors.muted),
                            ),
                            Text('${relDay(tb[i].date)} · ${tb[i].time}'),
                            Text('${tb[i].price} DH'),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: StatusBadge(status: tb[i].status.key),
                            ),
                          ],
                        ),
                    ],
                  )
                : const EmptyState(
                    icon: LucideIcons.calendarDays,
                    title: 'No bookings yet',
                    body: 'This tenant hasn’t received bookings.',
                  ),
          ),
        if (_tab == 'subscription')
          Column(
            children: [
              AdminPanel(
                title: 'Current plan',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      planById(t.plan).name,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    Text(
                      '${planById(t.plan).monthly} DH / month · ${t.status == TenantStatus.trial ? 'Trial ends in 9 days' : 'Renews on the 1st'}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final ft in planById(t.plan).features)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.circleCheck,
                              size: 15,
                              color: AppColors.lime,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              ft,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AdminPanel(
                title: 'Billing history',
                pad: false,
                child: Column(
                  children: [
                    for (int i = 0; i < 3; i++)
                      AdminTableRow(
                        flexes: const [10, 10, 10],
                        isLast: i == 2,
                        cells: [
                          Text(
                            DateFormat('MMMM y').format(
                              DateTime(
                                DateTime.now().year,
                                DateTime.now().month - i,
                                1,
                              ),
                            ),
                          ),
                          Text('${planById(t.plan).monthly} DH'),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: StatusBadge(
                              status: t.status == TenantStatus.suspended &&
                                      i == 0
                                  ? 'open'
                                  : 'paid',
                              label: t.status == TenantStatus.suspended &&
                                      i == 0
                                  ? 'Overdue'
                                  : null,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _iconLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 14, color: AppColors.fg),
          ),
        ),
      ],
    );
  }
}

class PlansAdminPage extends StatefulWidget {
  const PlansAdminPage({super.key});

  @override
  State<PlansAdminPage> createState() => _PlansAdminPageState();
}

class _PlansAdminPageState extends State<PlansAdminPage> {
  late List<
      ({
        PlanId id,
        String name,
        int monthly,
        int pitches,
        int staff,
        Map<String, bool> flags,
      })> _list;

  @override
  void initState() {
    super.initState();
    _list = plansList
        .map((p) => (
              id: p.id,
              name: p.name,
              monthly: p.monthly,
              pitches: p.pitches,
              staff: p.staff,
              flags: {
                'analytics': p.id != PlanId.starter,
                'pricing': p.id != PlanId.starter,
                'multivenue': p.id == PlanId.business,
                'priority': p.id == PlanId.business,
              },
            ))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    const base = {
      PlanId.starter: 14,
      PlanId.pro: 18,
      PlanId.business: 8,
    };
    int counts(PlanId id) =>
        s.tenants.where((t) => t.plan == id).length + base[id]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 12,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Plans & pricing',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: AppColors.fg,
                  ),
                ),
                Text(
                  'Changes apply to new subscriptions and renewals.',
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              ],
            ),
            PgButton(
              onPressed: () => s.toast('Plan configuration saved'),
              child: const Text('Save changes'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        for (int i = 0; i < _list.length; i++) ...[
          () {
            final p = _list[i];
            return AdminPanel(
              title: p.name,
              sub: '${counts(p.id)} active tenants',
              action: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: planColor[p.id],
                  shape: BoxShape.circle,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Field(
                    label: 'Monthly price (DH)',
                    value: '${p.monthly}',
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final n = int.tryParse(v) ?? p.monthly;
                      setState(() {
                        _list[i] = (
                          id: p.id,
                          name: p.name,
                          monthly: n,
                          pitches: p.pitches,
                          staff: p.staff,
                          flags: p.flags,
                        );
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Field(
                          label: 'Pitch limit',
                          value: '${p.pitches}',
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            final n = int.tryParse(v) ?? p.pitches;
                            setState(() {
                              _list[i] = (
                                id: p.id,
                                name: p.name,
                                monthly: p.monthly,
                                pitches: n,
                                staff: p.staff,
                                flags: p.flags,
                              );
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Field(
                          label: 'Staff limit',
                          value: '${p.staff}',
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            final n = int.tryParse(v) ?? p.staff;
                            setState(() {
                              _list[i] = (
                                id: p.id,
                                name: p.name,
                                monthly: p.monthly,
                                pitches: p.pitches,
                                staff: n,
                                flags: p.flags,
                              );
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.only(top: 16),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: Column(
                      children: [
                        for (final entry in const [
                          ('analytics', 'Revenue analytics'),
                          ('pricing', 'Dynamic pricing'),
                          ('multivenue', 'Multi-venue'),
                          ('priority', 'Priority support'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  entry.$2,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Toggle(
                                  on: p.flags[entry.$1] ?? false,
                                  onChanged: (val) => setState(() {
                                    final nextFlags = Map<String, bool>.from(
                                      p.flags,
                                    )..[entry.$1] = val;
                                    _list[i] = (
                                      id: p.id,
                                      name: p.name,
                                      monthly: p.monthly,
                                      pitches: p.pitches,
                                      staff: p.staff,
                                      flags: nextFlags,
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                      children: [
                        const TextSpan(text: 'MRR contribution · '),
                        TextSpan(
                          text: fmtDH(p.monthly * counts(p.id)),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }(),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class ModerationPage extends StatefulWidget {
  const ModerationPage({super.key});

  @override
  State<ModerationPage> createState() => _ModerationPageState();
}

class _ModerationPageState extends State<ModerationPage> {
  String _tab = 'pitches';
  String? _sel;
  final Map<String, bool> _checks = {
    'location': true,
    'photos': false,
    'license': false,
  };

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final queue =
        s.pitches.where((p) => p.status == PitchStatus.pending).toList();
    final recent = s.pitches
        .where((p) => p.submittedAt != null && p.status != PitchStatus.pending)
        .toList();
    Pitch? p;
    if (queue.isNotEmpty) {
      p = queue.firstWhere((x) => x.id == _sel, orElse: () => queue.first);
    }
    final flagged = s.reviews.where((r) => r.flagged).toList();
    final allChecked = _checks.values.every((v) => v);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Segmented<String>(
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
            options: [
              SegmentedOption(
                value: 'pitches',
                label: const Text('Pitch approvals'),
                count: queue.length,
              ),
              SegmentedOption(
                value: 'reports',
                label: const Text('Reported content'),
                count: flagged.length,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (_tab == 'pitches')
          (queue.isNotEmpty && p != null)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AdminPanel(
                      title: 'Pending approvals',
                      pad: false,
                      child: Column(
                        children: [
                          for (int i = 0; i < queue.length; i++)
                            InkWell(
                              onTap: () => setState(() => _sel = queue[i].id),
                              child: Container(
                                color: p.id == queue[i].id
                                    ? AppColors.forest.withValues(alpha: 0.5)
                                    : Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: i < queue.length - 1
                                    ? const BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: AppColors.line,
                                          ),
                                        ),
                                      )
                                    : null,
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: PitchPhoto(
                                        source: queue[i].images.firstOrNull,
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            queue[i].name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                          Text(
                                            '${s.tenants.where((t) => t.id == queue[i].tenantId).firstOrNull?.name ?? ''} · ${queue[i].submittedAt != null ? timeAgo(queue[i].submittedAt!) : ''}',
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
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AdminPanel(
                      pad: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: SizedBox(
                              height: 176,
                              child: Row(
                                children: [
                                  if (p.images.isEmpty)
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: const PitchPhoto(
                                          source: null,
                                          height: 176,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    )
                                  else
                                    for (int i = 0;
                                        i < p.images.take(3).length;
                                        i++) ...[
                                      Expanded(
                                        flex: i == 0 && p.images.length > 1
                                            ? 2
                                            : 1,
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: PitchPhoto(
                                            source: p.images[i],
                                            height: 176,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                      if (i < p.images.take(3).length - 1)
                                        const SizedBox(width: 4),
                                    ],
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.name,
                                            style: const TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                          Text(
                                            '${p.address}, ${p.city} · ${s.tenants.where((t) => t.id == p!.tenantId).firstOrNull?.name ?? ''}',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const StatusBadge(status: 'review'),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  p.description.isNotEmpty
                                      ? p.description
                                      : 'No description provided.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.5,
                                    color: AppColors.fg.withValues(alpha: 0.8),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                GridView.count(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  childAspectRatio: 2.3,
                                  children: [
                                    _specBox('Format', p.format.label),
                                    _specBox('Surface', p.surface),
                                    _specBox(
                                      'Price',
                                      '${p.price}–${p.weekendPrice} DH/h',
                                    ),
                                    _specBox('Hours', '${p.open}–${p.close}'),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final f in p.facilities) Tag(child: Text(f)),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                const Text(
                                  'Verification checklist',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.fg,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: AppColors.line),
                                  ),
                                  child: Column(
                                    children: [
                                      for (final entry in const [
                                        (
                                          'location',
                                          'GPS location matches address',
                                        ),
                                        (
                                          'photos',
                                          'Photos are authentic & recent',
                                        ),
                                        (
                                          'license',
                                          'Business registration verified',
                                        ),
                                      ])
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                          decoration: entry.$1 != 'license'
                                              ? const BoxDecoration(
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: AppColors.line,
                                                    ),
                                                  ),
                                                )
                                              : null,
                                          child: Row(
                                            children: [
                                              Icon(
                                                _checks[entry.$1]!
                                                    ? LucideIcons.circleCheck
                                                    : LucideIcons.shieldAlert,
                                                size: 16,
                                                color: _checks[entry.$1]!
                                                    ? AppColors.lime
                                                    : AppColors.warn,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  entry.$2,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    color: AppColors.fg,
                                                  ),
                                                ),
                                              ),
                                              Toggle(
                                                on: _checks[entry.$1]!,
                                                onChanged: (v) => setState(
                                                  () => _checks[entry.$1] = v,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    PgButton(
                                      variant: PgButtonVariant.danger,
                                      icon: LucideIcons.x,
                                      onPressed: () {
                                        s.moderatePitch(
                                          p!.id,
                                          PitchStatus.rejected,
                                        );
                                        s.toast(
                                          'Changes requested from owner',
                                          ToastTone.info,
                                        );
                                      },
                                      child: const Text('Request changes'),
                                    ),
                                    PgButton(
                                      icon: LucideIcons.circleCheck,
                                      onPressed: allChecked
                                          ? () {
                                              final name = p!.name;
                                              s.moderatePitch(
                                                p.id,
                                                PitchStatus.published,
                                              );
                                              setState(() {
                                                _checks['location'] = true;
                                                _checks['photos'] = false;
                                                _checks['license'] = false;
                                              });
                                              s.toast(
                                                '$name is now live on the marketplace',
                                              );
                                            }
                                          : null,
                                      child: const Text('Approve & publish'),
                                    ),
                                  ],
                                ),
                                if (!allChecked)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 8),
                                    child: Text(
                                      'Complete all checks to approve.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : AdminPanel(
                  child: EmptyState(
                    icon: LucideIcons.shieldCheck,
                    title: 'Queue is clear',
                    body: recent.isNotEmpty
                        ? 'Last decision: ${recent.last.name} (${recent.last.status.name}).'
                        : 'New pitch submissions from owners appear here.',
                  ),
                )
        else
          AdminPanel(
            title: 'Reported content',
            pad: false,
            child: flagged.isNotEmpty
                ? Column(
                    children: [
                      for (int i = 0; i < flagged.length; i++)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          decoration: i < flagged.length - 1
                              ? const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: AppColors.line),
                                  ),
                                )
                              : null,
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppColors.bad.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  LucideIcons.flag,
                                  size: 18,
                                  color: AppColors.bad,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Review on ${s.maybePitchById(flagged[i].pitchId)?.name ?? ''} · reported as spam',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                    Text(
                                      '“${flagged[i].text}” — ${flagged[i].author}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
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
                                onPressed: () {
                                  s.moderateReview(flagged[i].id, false);
                                  s.toast('Report dismissed', ToastTone.info);
                                },
                                child: const Text('Keep'),
                              ),
                              const SizedBox(width: 8),
                              PgButton(
                                size: PgButtonSize.sm,
                                variant: PgButtonVariant.danger,
                                icon: LucideIcons.trash2,
                                onPressed: () {
                                  s.moderateReview(flagged[i].id, true);
                                  s.toast('Review removed');
                                },
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  )
                : const EmptyState(
                    icon: LucideIcons.flag,
                    title: 'No open reports',
                    body: 'Reported reviews and photos will appear here.',
                  ),
          ),
      ],
    );
  }

  Widget _specBox(String label, String val) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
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
      ),
    );
  }
}
