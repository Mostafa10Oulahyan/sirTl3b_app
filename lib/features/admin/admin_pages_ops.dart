import 'dart:math';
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

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  String _tab = 'players';
  String _q = '';
  final Set<String> _suspended = <String>{};

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final players = <List<String>>[
      if (s.useMockData) ...[
        [s.profile.name, s.profile.city, '24 bookings', s.profile.email],
        ['Hamza Naciri', 'Casablanca', '18 bookings', 'hamza.naciri@sirtl3b.ma'],
        ['Amine Zahra', 'Casablanca', '15 bookings', 'amine.zahra@sirtl3b.ma'],
        ['Nadia Fassi', 'Tangier', '9 bookings', 'nadia.fassi@sirtl3b.ma'],
        ['Yassine Kettani', 'Rabat', '12 bookings', 'yassine.kettani@sirtl3b.ma'],
        [
          'Rachid Alami',
          'Casablanca',
          '6 bookings · 2 no-shows',
          'rachid.alami@sirtl3b.ma',
        ],
        ['Soufiane Haddad', 'Tangier', '7 bookings', 'soufiane.haddad@sirtl3b.ma'],
        ['Zakaria Amrani', 'Tetouan', '3 bookings', 'zakaria.amrani@sirtl3b.ma'],
      ] else ...[
        for (final name in s.bookings.map((b) => b.customer.name).toSet())
          () {
            final mine = s.bookings.where((b) => b.customer.name == name).toList();
            return [
              name,
              s.maybePitchById(mine.first.pitchId)?.city ?? '—',
              '${mine.length} booking${mine.length == 1 ? '' : 's'}',
              mine.first.customer.email,
            ];
          }(),
      ],
    ];

    final rows = _tab == 'players'
        ? players
        : _tab == 'owners'
            ? [
                for (final t in s.tenants) [t.owner, t.city, t.name, t.email],
              ]
            : [
                for (final st in s.staff)
                  [
                    st.name,
                    s.activeTenant.city,
                    '${st.role.label} · ${s.activeTenant.name}',
                    st.email,
                  ],
                if (s.useMockData)
                  [
                    'Imad Bouzid',
                    'Rabat',
                    'Receptionist · City Soccer Arena',
                    'imad.bouzid@citysoccer.ma',
                  ],
              ];

    final list = rows
        .where((r) => r.join(' ').toLowerCase().contains(_q.toLowerCase()))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (_, c) {
            final cols = c.maxWidth >= 600 ? 3 : 1;
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: cols,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: cols == 1 ? 2.6 : 1.75,
              children: [
                const AdminKpi(
                  label: 'Players',
                  value: '12,480',
                  delta: '+14.2%',
                  icon: LucideIcons.users,
                ),
                AdminKpi(
                  label: 'Owners',
                  value: '${s.tenants.length + 40}',
                  delta: '+6',
                  icon: LucideIcons.building2,
                ),
                const AdminKpi(
                  label: 'Staff accounts',
                  value: '131',
                  delta: '+9',
                  icon: LucideIcons.shieldCheck,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: Segmented<String>(
                value: _tab,
                onChanged: (v) => setState(() => _tab = v),
                options: const [
                  SegmentedOption(value: 'players', label: Text('Players')),
                  SegmentedOption(value: 'owners', label: Text('Owners')),
                  SegmentedOption(value: 'staff', label: Text('Staff')),
                ],
              ),
            ),
            SizedBox(
              width: 280,
              child: Field(
                icon: LucideIcons.search,
                placeholder: 'Search users',
                value: _q,
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AdminPanel(
          pad: false,
          child: AdminTable(
            headers: [
              'Name',
              'City',
              _tab == 'players'
                  ? 'Activity'
                  : _tab == 'owners'
                      ? 'Business'
                      : 'Role',
              'Email',
              'Status',
              '',
            ],
            flexes: const [20, 10, 20, 14, 10, 10],
            rows: [
              for (int i = 0; i < list.length; i++)
                () {
                  final r = list[i];
                  final off = _suspended.contains(r[0]);
                  return AdminTableRow(
                    flexes: const [20, 10, 20, 14, 10, 10],
                    isLast: i == list.length - 1,
                    cells: [
                      Row(
                        children: [
                          Avatar(name: r[0], size: 30),
                          const SizedBox(width: 10),
                          Expanded(child: Text(r[0])),
                        ],
                      ),
                      Text(
                        r[1],
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Text(
                        r[2],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        r[3],
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(
                          status: off ? 'suspended' : 'active',
                        ),
                      ),
                      PgButton(
                        size: PgButtonSize.sm,
                        variant: PgButtonVariant.ghost,
                        onPressed: () {
                          setState(() {
                            if (off) {
                              _suspended.remove(r[0]);
                            } else {
                              _suspended.add(r[0]);
                            }
                          });
                          s.toast(
                            off ? '${r[0]} reactivated' : '${r[0]} suspended',
                            ToastTone.info,
                          );
                        },
                        child: Text(off ? 'Restore' : 'Suspend'),
                      ),
                    ],
                  );
                }(),
            ],
          ),
        ),
      ],
    );
  }
}

class BookingsPage extends StatefulWidget {
  const BookingsPage({super.key});

  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage> {
  String _status = 'all';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final disputes = s.disputes;
    final openDisputesCount =
        disputes.where((d) => d.status == DisputeStatus.open).length;
    final list = s.bookings
        .where((b) => _status == 'all' || b.status.key == _status)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final todayCount = s.bookings.where((b) => b.date == dayKey(0)).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (_, c) {
            final cols = c.maxWidth >= 700 ? 2 : 1;
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: cols,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: cols == 1 ? 2.5 : 2.1,
              children: [
                AdminKpi(
                  label: 'Bookings today',
                  value: '${todayCount + 186}',
                  delta: '+8.1%',
                  icon: LucideIcons.calendarDays,
                ),
                AdminKpi(
                  label: 'Pending confirmation',
                  value:
                      '${s.bookings.where((b) => b.status == BookingStatus.pending).length + 23}',
                  icon: LucideIcons.activity,
                ),
                const AdminKpi(
                  label: 'Cancellation rate',
                  value: '4.2%',
                  icon: LucideIcons.x,
                ),
                AdminKpi(
                  label: 'Open disputes',
                  value: '$openDisputesCount',
                  icon: LucideIcons.shieldAlert,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Booking activity',
          sub: 'Live across all venues',
          pad: false,
          action: SizedBox(
            width: 145,
            child: PgSelect(
              value: _status == 'all' ? 'All statuses' : _status,
              options: const [
                'All statuses',
                'pending',
                'confirmed',
                'checked-in',
                'completed',
                'cancelled',
                'rejected',
                'no-show',
              ],
              onChanged: (v) => setState(
                () => _status = v == 'All statuses' ? 'all' : v,
              ),
            ),
          ),
          child: AdminTable(
            headers: const [
              'Booking',
              'Player',
              'Venue',
              'When',
              'Amount',
              'Status',
            ],
            flexes: const [11, 14, 16, 14, 9, 11],
            rows: [
              for (int i = 0; i < list.length; i++)
                () {
                  final b = list[i];
                  final p = s.pitchById(b.pitchId);
                  final tenantName = s.tenants
                          .where((t) => t.id == p.tenantId)
                          .firstOrNull
                          ?.name ??
                      '';
                  return AdminTableRow(
                    flexes: const [11, 14, 16, 14, 9, 11],
                    isLast: i == list.length - 1,
                    cells: [
                      Text(
                        b.code,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: AppColors.lime,
                        ),
                      ),
                      Text(b.customer.name),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            tenantName,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${relDay(b.date)} · ${b.time}–${endTime(b.time, b.duration)}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Text('${b.price} DH'),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(status: b.status.key),
                      ),
                    ],
                  );
                }(),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Attendance & booking disputes',
          sub: 'Synced with venue & player dispute records',
          child: disputes.isEmpty
              ? const Text(
                  'No disputes submitted.',
                  style: TextStyle(color: AppColors.muted),
                )
              : Column(
                  children: [
                    for (int i = 0; i < disputes.length; i++) ...[
                      DisputeReviewCard(
                        dispute: disputes[i],
                        actor: Role.admin,
                      ),
                      if (i < disputes.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class FinancesPage extends StatelessWidget {
  const FinancesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final mrr = computeMrr(s);
    final now = DateTime.now();
    final months = [
      for (int i = 0; i < 6; i++)
        DateFormat('MMM').format(DateTime(now.year, now.month - 5 + i, 1)),
    ];
    final subs = <double>[6900, 7800, 8900, 10200, 11400, mrr.toDouble()];
    final maxSub = subs.reduce(max);

    final payments = [
      for (int i = 0; i < s.tenants.length; i++)
        () {
          final t = s.tenants[i];
          return (
            id: 'INV-${2400 + i}',
            tenant: t.name,
            plan: planById(t.plan).name,
            amount: planById(t.plan).monthly,
            method: i % 3 == 0 ? 'Bank transfer' : 'Card (CMI)',
            status: t.status == TenantStatus.suspended ? 'open' : 'paid',
            date: relDay(dayKey(-i)),
          );
        }(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (_, c) {
            final cols = c.maxWidth >= 700 ? 2 : 1;
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: cols,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: cols == 1 ? 2.5 : 2.1,
              children: [
                AdminKpi(
                  label: 'Monthly recurring revenue',
                  value: fmtDH(mrr),
                  delta: '+9.4%',
                  icon: LucideIcons.wallet,
                ),
                AdminKpi(
                  label: 'Subscription revenue (YTD)',
                  value: fmtDH(58200 + mrr),
                  delta: '+31%',
                  icon: LucideIcons.creditCard,
                ),
                AdminKpi(
                  label: 'Platform revenue (YTD)',
                  value: fmtDH(71600 + mrr),
                  delta: '+27%',
                  icon: LucideIcons.chartColumn,
                ),
                const AdminKpi(
                  label: 'Booking value at venues',
                  value: '4.8M DH',
                  delta: '+18%',
                  icon: LucideIcons.trendingUp,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Subscription revenue',
          sub: 'Last 6 months',
          child: SizedBox(
            height: 224,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < subs.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: i < subs.length - 1 ? 12 : 0,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${(subs[i] / 1000).toStringAsFixed(1)}k',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: (subs[i] / maxSub) * 0.9,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: i == subs.length - 1
                                        ? AppColors.lime
                                        : AppColors.forest,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            months[i],
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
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
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Revenue mix',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in const [
                ('Pro subscriptions', 52),
                ('Business subscriptions', 31),
                ('Starter subscriptions', 11),
                ('Featured listings', 6),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            row.$1,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            '${row.$2}%',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      PgProgress(value: row.$2.toDouble(), height: 6),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Players pay venues directly (cash at venue). SIR TL3B earns from SaaS subscriptions and promoted placements.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AdminPanel(
          title: 'Payment history',
          pad: false,
          action: PgButton(
            size: PgButtonSize.sm,
            variant: PgButtonVariant.secondary,
            onPressed: () => s.toast('CSV export started'),
            child: const Text('Export CSV'),
          ),
          child: AdminTable(
            headers: const [
              'Invoice',
              'Tenant',
              'Plan',
              'Amount',
              'Method',
              'Date',
              'Status',
            ],
            flexes: const [10, 20, 10, 10, 12, 10, 10],
            rows: [
              for (int i = 0; i < payments.length; i++)
                AdminTableRow(
                  flexes: const [10, 20, 10, 10, 12, 10, 10],
                  isLast: i == payments.length - 1,
                  cells: [
                    Text(
                      payments[i].id,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    Text(payments[i].tenant),
                    Text(payments[i].plan),
                    Text('${payments[i].amount} DH'),
                    Text(
                      payments[i].method,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    Text(
                      payments[i].date,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatusBadge(
                        status: payments[i].status,
                        label: payments[i].status == 'open' ? 'Overdue' : null,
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
}

class PlatformSettingsPage extends StatefulWidget {
  const PlatformSettingsPage({super.key});

  @override
  State<PlatformSettingsPage> createState() => _PlatformSettingsPageState();
}

class _PlatformSettingsPageState extends State<PlatformSettingsPage> {
  String _tab = 'general';
  final Map<String, bool> _langs = {'en': true, 'fr': true, 'ar': true};
  List<String> _formats = [for (final f in formats) f.label];
  List<String> _facilities = List<String>.from(facilities);
  String _newCat = '';
  final Map<String, bool> _notif = {
    'in_app': true,
    'email': true,
    'push': true,
    'digest': false,
  };

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in const [
                ('general', 'General', LucideIcons.settings),
                ('categories', 'Categories', LucideIcons.layers),
                ('notifications', 'Notifications', LucideIcons.bell),
                ('support', 'Support', LucideIcons.messageCircle),
              ]) ...[
                GestureDetector(
                  onTap: () => setState(() => _tab = item.$1),
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _tab == item.$1
                          ? AppColors.surface
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: _tab == item.$1
                          ? Border.all(color: AppColors.line)
                          : null,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item.$3,
                          size: 16,
                          color: _tab == item.$1
                              ? AppColors.fg
                              : AppColors.muted,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: _tab == item.$1
                                ? AppColors.fg
                                : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (_tab == 'general')
          AdminPanel(
            title: 'General',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Field(label: 'Platform name', value: 'SIR TL3B'),
                const SizedBox(height: 12),
                const Field(label: 'Default currency', value: 'MAD (DH)'),
                const SizedBox(height: 12),
                const Field(
                  label: 'Support email',
                  value: 'support@sirtl3b.ma',
                ),
                const SizedBox(height: 12),
                const Field(
                  label: 'Default cancellation window',
                  value: '6 hours',
                ),
                const SizedBox(height: 24),
                const Text(
                  'Languages',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.fg,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Column(
                    children: [
                      for (final entry in const [
                        ('en', 'English', 'LTR · default'),
                        ('fr', 'Français', 'LTR'),
                        ('ar', 'العربية', 'RTL · mirrored layouts'),
                      ])
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: entry.$1 != 'ar'
                              ? const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: AppColors.line),
                                  ),
                                )
                              : null,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.$2,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  Text(
                                    entry.$3,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                              Toggle(
                                on: _langs[entry.$1]!,
                                onChanged: (v) =>
                                    setState(() => _langs[entry.$1] = v),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: PgButton(
                    onPressed: () => s.toast('Settings saved'),
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        if (_tab == 'categories') ...[
          AdminPanel(
            title: 'Pitch formats',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _formats)
                  _removableTag(
                    f,
                    () => setState(
                      () => _formats = _formats.where((x) => x != f).toList(),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AdminPanel(
            title: 'Facilities',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in _facilities)
                      _removableTag(
                        f,
                        () => setState(
                          () => _facilities =
                              _facilities.where((x) => x != f).toList(),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Field(
                        placeholder: 'Add facility, e.g. Prayer room',
                        value: _newCat,
                        onChanged: (v) => setState(() => _newCat = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PgButton(
                      size: PgButtonSize.sm,
                      icon: LucideIcons.plus,
                      onPressed: _newCat.trim().isEmpty
                          ? null
                          : () => setState(() {
                                _facilities = [..._facilities, _newCat.trim()];
                                _newCat = '';
                              }),
                      child: const Text('Add'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (_tab == 'notifications')
          AdminPanel(
            title: 'Notification channels',
            child: Column(
              children: [
                for (final entry in const [
                  (
                    'in_app',
                    'In-app booking updates',
                    'Realtime confirmations, reminders, and check-ins',
                  ),
                  ('email', 'Email receipts & verification', 'Clerk & workspace emails'),
                  ('push', 'Firebase FCM push notifications', 'Android & iOS mobile apps'),
                  (
                    'digest',
                    'Weekly owner digest',
                    'Performance summary every Monday',
                  ),
                ])
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: entry.$1 != 'digest'
                        ? const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: AppColors.line),
                            ),
                          )
                        : null,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.$2,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.fg,
                                ),
                              ),
                              Text(
                                entry.$3,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Toggle(
                          on: _notif[entry.$1]!,
                          onChanged: (v) =>
                              setState(() => _notif[entry.$1] = v),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (_tab == 'support')
          AdminPanel(
            title: 'Support channels',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Field(
                  label: 'Support email',
                  icon: LucideIcons.mail,
                  value: 'help@sirtl3b.ma',
                ),
                const SizedBox(height: 12),
                const Field(
                  label: 'Help center',
                  icon: LucideIcons.globe,
                  value: 'https://help.sirtl3b.ma',
                ),
                const SizedBox(height: 12),
                const Field(
                  label: 'Hours',
                  value: 'Every day · 09:00 – 23:00',
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: PgButton(
                    onPressed: () => s.toast('Support settings saved'),
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _removableTag(String label, VoidCallback onRemove) {
    return Container(
      height: 36,
      padding: const EdgeInsets.only(left: 14, right: 8),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppColors.fg),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
              alignment: Alignment.center,
              child: const Icon(
                LucideIcons.x,
                size: 12,
                color: AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
