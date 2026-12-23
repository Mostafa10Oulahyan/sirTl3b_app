import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';
import '../venue/venue_widgets.dart';

class DesignSystemScreen extends StatefulWidget {
  const DesignSystemScreen({super.key, required this.onClose});
  final VoidCallback onClose;

  @override
  State<DesignSystemScreen> createState() => _DesignSystemScreenState();
}

class _DesignSystemScreenState extends State<DesignSystemScreen> {
  String _seg = 'a';
  bool _on = true;
  int _stars = 4;
  String _date = dayKey(0);
  int _price = 250;
  bool _err = true;
  String _tab = 'home';
  String _city = 'Casablanca';

  static const _colors = [
    ('Lime · Primary', '#B8F36B', AppColors.lime),
    ('Forest · Primary dark', '#1D382B', AppColors.forest),
    ('Ink · Background', '#101510', AppColors.ink),
    ('Surface', '#1A211B', AppColors.surface),
    ('Raised', '#222B23', AppColors.raised),
    ('Muted · Secondary', '#8C9A8E', AppColors.muted),
    ('Text', '#F5F7F3', AppColors.fg),
    ('Success', '#4CAF75', AppColors.ok),
    ('Warning', '#E9B949', AppColors.warn),
    ('Error', '#E15B5B', AppColors.bad),
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.9),
                    border: const Border(
                      bottom: BorderSide(color: AppColors.line),
                    ),
                  ),
                  child: Row(
                    children: [
                      PgButton(
                        variant: PgButtonVariant.secondary,
                        size: PgButtonSize.sm,
                        icon: LucideIcons.arrowLeft,
                        onPressed: widget.onClose,
                        child: const Text('Back to prototype'),
                      ),
                      const SizedBox(width: 12),
                      const Logo(size: 24),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: Text(
                          'Design system · v1.0',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'FOUNDATIONS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.9,
                            color: AppColors.lime,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Built for the pitch.',
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.8,
                            color: AppColors.fg,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'One system shared by the Player, Owner, Staff and Admin experiences. Dark, athletic and precise — Inter typography, a 4-point spacing grid, 12/16/24 px radii and Lucide icons at 1.8 stroke.',
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 40),
                        _Block(
                          title: 'Brand Identity · SIR TL3B',
                          child: PgCard(
                            padding: const EdgeInsets.all(20),
                            child: Wrap(
                              spacing: 32,
                              runSpacing: 20,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: const [
                                Logo(size: 40),
                                SecondaryLogo(height: 120),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                        _Block(
                          title: 'Color',
                          child: GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 200,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 1.15,
                            ),
                            itemCount: _colors.length,
                            itemBuilder: (_, i) {
                              final c = _colors[i];
                              return Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.line),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: ColoredBox(color: c.$3),
                                    ),
                                    Container(
                                      color: AppColors.surface,
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            c.$1,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                          Text(
                                            c.$2,
                                            style: const TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 11,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        _Block(
                          title: 'Typography',
                          child: PgCard(
                            clip: true,
                            child: Column(
                              children: [
                                _typeRow(
                                  'Display · 32/600',
                                  'Ready for your next match?',
                                  const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.6,
                                    color: AppColors.fg,
                                  ),
                                ),
                                _typeRow(
                                  'Title · 28/600',
                                  'Atlas Football',
                                  const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.5,
                                    color: AppColors.fg,
                                  ),
                                ),
                                _typeRow(
                                  'Heading · 17/600',
                                  'Available today',
                                  const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.fg,
                                  ),
                                ),
                                _typeRow(
                                  'Body · 15/400',
                                  'Rooftop 5-a-side pitch overlooking the Corniche.',
                                  TextStyle(
                                    fontSize: 15,
                                    color:
                                        AppColors.fg.withValues(alpha: 0.8),
                                  ),
                                ),
                                _typeRow(
                                  'Caption · 13/400',
                                  'Ain Diab, Casablanca · 1.2 km',
                                  const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.muted,
                                  ),
                                ),
                                _typeRow(
                                  'Label · 11/600 caps',
                                  'BOOKING ID',
                                  const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.54,
                                    color: AppColors.muted,
                                  ),
                                  isLast: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                        _Block(
                          title: 'Buttons',
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              PgButton(
                                onPressed: () {},
                                child: const Text('Book now'),
                              ),
                              PgButton(
                                variant: PgButtonVariant.secondary,
                                onPressed: () {},
                                child: const Text('Secondary'),
                              ),
                              PgButton(
                                variant: PgButtonVariant.outline,
                                onPressed: () {},
                                child: const Text('Outline'),
                              ),
                              PgButton(
                                variant: PgButtonVariant.ghost,
                                onPressed: () {},
                                child: const Text('Ghost'),
                              ),
                              PgButton(
                                variant: PgButtonVariant.danger,
                                onPressed: () {},
                                child: const Text('Cancel booking'),
                              ),
                              PgButton(
                                size: PgButtonSize.lg,
                                icon: LucideIcons.plus,
                                onPressed: () {},
                                child: const Text('Large with icon'),
                              ),
                              PgButton(
                                size: PgButtonSize.sm,
                                onPressed: () {},
                                child: const Text('Small'),
                              ),
                              const PgButton(
                                loading: true,
                                onPressed: null,
                                child: Text('Loading'),
                              ),
                              const PgButton(
                                onPressed: null,
                                child: Text('Disabled'),
                              ),
                              PgIconButton(
                                icon: LucideIcons.bell,
                                label: 'Notifications',
                                badge: 3,
                                onPressed: () {},
                              ),
                              PgIconButton(
                                icon: LucideIcons.heart,
                                label: 'Save',
                                onPressed: () {},
                              ),
                            ],
                          ),
                        ),
                        _Block(
                          title: 'Inputs & controls',
                          child: Column(
                            children: [
                              const Field(
                                label: 'Email',
                                icon: LucideIcons.mail,
                                placeholder: 'you@example.ma',
                              ),
                              const SizedBox(height: 12),
                              const Field(
                                label: 'Username',
                                value: 'yb',
                                error: 'Username must be at least 3 characters',
                              ),
                              const SizedBox(height: 12),
                              PgSelect(
                                label: 'City',
                                value: _city,
                                onChanged: (v) => setState(() => _city = v),
                                options: const [
                                  'Casablanca',
                                  'Rabat',
                                  'Marrakech',
                                ],
                              ),
                              const SizedBox(height: 16),
                              Segmented<String>(
                                value: _seg,
                                onChanged: (v) => setState(() => _seg = v),
                                options: const [
                                  SegmentedOption(
                                    value: 'a',
                                    label: Text('Upcoming'),
                                    count: 2,
                                  ),
                                  SegmentedOption(
                                    value: 'b',
                                    label: Text('Past'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Wrap(
                                spacing: 8,
                                children: [
                                  PgChip(active: true, child: Text('5v5')),
                                  PgChip(child: Text('7v7')),
                                  PgChip(
                                    icon: LucideIcons.search,
                                    child: Text('Tonight'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Toggle(
                                    on: _on,
                                    onChanged: (v) => setState(() => _on = v),
                                  ),
                                  const SizedBox(width: 16),
                                  StepperControl(
                                    value: _price,
                                    onChanged: (v) =>
                                        setState(() => _price = v),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  StarInput(
                                    value: _stars,
                                    onChanged: (v) =>
                                        setState(() => _stars = v),
                                  ),
                                  const SizedBox(width: 16),
                                  const Rating(
                                    value: 4.8,
                                    count: 128,
                                    large: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Row(
                                children: [
                                  Avatar(name: 'Youssef Benali'),
                                  SizedBox(width: 8),
                                  Avatar(
                                    name: 'Atlas Sports',
                                    tone: AvatarTone.lime,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const PgProgress(value: 64),
                            ],
                          ),
                        ),
                        _Block(
                          title: 'Status & tags',
                          child: const Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              StatusBadge(status: 'pending'),
                              StatusBadge(status: 'confirmed'),
                              StatusBadge(status: 'checked-in'),
                              StatusBadge(status: 'completed'),
                              StatusBadge(status: 'cancelled'),
                              StatusBadge(status: 'rejected'),
                              StatusBadge(status: 'no-show'),
                              StatusBadge(status: 'published'),
                              StatusBadge(status: 'review'),
                              StatusBadge(status: 'active'),
                              StatusBadge(status: 'trial'),
                              StatusBadge(status: 'suspended'),
                              StatusBadge(status: 'paid'),
                              Tag(
                                tone: TagTone.lime,
                                child: Text('Most popular'),
                              ),
                              Tag(child: Text('Synthetic')),
                            ],
                          ),
                        ),
                        _Block(
                          title: 'Date selector & time slots',
                          child: PgCard(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Column(
                              children: [
                                DateStrip(
                                  value: _date,
                                  days: 7,
                                  onChanged: (d) => setState(() => _date = d),
                                ),
                                const SizedBox(height: 20),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  child: GridView.count(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    crossAxisCount: 3,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                    childAspectRatio: 1.5,
                                    children: const [
                                      SlotChip(
                                        time: '17:00',
                                        price: 200,
                                        state: SlotVisual.available,
                                      ),
                                      SlotChip(
                                        time: '19:00',
                                        price: 250,
                                        state: SlotVisual.peak,
                                      ),
                                      SlotChip(
                                        time: '20:00',
                                        price: 250,
                                        state: SlotVisual.selected,
                                      ),
                                      SlotChip(
                                        time: '21:00',
                                        state: SlotVisual.booked,
                                      ),
                                      SlotChip(
                                        time: '22:00',
                                        state: SlotVisual.blocked,
                                      ),
                                      SlotChip(
                                        time: '16:00',
                                        state: SlotVisual.unavailable,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _Block(
                          title: 'Cards',
                          child: Column(
                            children: [
                              PitchCard(
                                pitch: s.pitches[0],
                                slotsLeft: 4,
                                onOpen: () => s.toast(
                                  'Opens pitch details',
                                  ToastTone.info,
                                ),
                              ),
                              const SizedBox(height: 12),
                              PitchCard(
                                variant: PitchCardVariant.row,
                                pitch: s.pitches[2],
                                slotsLeft: 0,
                                onOpen: () {},
                              ),
                              const SizedBox(height: 12),
                              const PitchSkeleton(),
                              const SizedBox(height: 12),
                              PgCard(
                                clip: true,
                                child: Column(
                                  children: [
                                    for (int i = 4; i < 7; i++)
                                      VenueBookingRow(
                                        b: s.bookings[i],
                                        isLast: i == 6,
                                        onOpen: () {},
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              PgCard(
                                clip: true,
                                child: Column(
                                  children: [
                                    const ListRow(
                                      icon: LucideIcons.user,
                                      title: 'Edit profile',
                                      subtitle: '+212 6 61 23 45 78',
                                    ),
                                    ListRow(
                                      icon: LucideIcons.bell,
                                      title: 'Notifications',
                                      right: Toggle(
                                        on: _on,
                                        onChanged: (v) =>
                                            setState(() => _on = v),
                                      ),
                                    ),
                                    const ListRow(
                                      icon: LucideIcons.calendarDays,
                                      title: 'Delete account',
                                      danger: true,
                                      isLast: true,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        _Block(
                          title: 'Charts',
                          child: Column(
                            children: [
                              PgCard(
                                padding: const EdgeInsets.all(20),
                                child: BarChart(
                                  values: const [
                                    1850,
                                    2120,
                                    1640,
                                    2380,
                                    2910,
                                    3420,
                                    2600,
                                  ],
                                  labels: const [
                                    'M',
                                    'T',
                                    'W',
                                    'T',
                                    'F',
                                    'S',
                                    'S',
                                  ],
                                  format: (v) => '${v.round()} DH',
                                ),
                              ),
                              const SizedBox(height: 12),
                              const PgCard(
                                padding: EdgeInsets.all(20),
                                child: LineChart(
                                  values: [12, 18, 15, 24, 28, 33, 41],
                                  labels: [
                                    'Jan',
                                    'Feb',
                                    'Mar',
                                    'Apr',
                                    'May',
                                    'Jun',
                                    'Jul',
                                  ],
                                  height: 140,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const PgCard(
                                padding: EdgeInsets.all(20),
                                child: Center(
                                  child: DonutChart(
                                    parts: [
                                      DonutPart(
                                        value: 18,
                                        color: AppColors.lime,
                                      ),
                                      DonutPart(value: 8, color: AppColors.ok),
                                      DonutPart(
                                        value: 14,
                                        color: AppColors.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _Block(
                          title: 'Feedback states',
                          child: Column(
                            children: [
                              const PgCard(
                                child: EmptyState(
                                  icon: LucideIcons.calendarDays,
                                  title: 'No bookings yet',
                                  body: 'Your matches will show here.',
                                  action: 'Find a pitch',
                                ),
                              ),
                              const SizedBox(height: 12),
                              PgCard(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                child: _err
                                    ? ErrorState(
                                        onRetry: () =>
                                            setState(() => _err = false),
                                      )
                                    : Column(
                                        children: [
                                          const SuccessMark(size: 56),
                                          const SizedBox(height: 16),
                                          const Text(
                                            'Loaded',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                setState(() => _err = true),
                                            child: const Text(
                                              'Show error again',
                                              style: TextStyle(
                                                color: AppColors.lime,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                              const SizedBox(height: 12),
                              const PgCard(
                                padding: EdgeInsets.all(24),
                                child: Column(
                                  children: [
                                    SuccessMark(size: 64),
                                    SizedBox(height: 12),
                                    Text(
                                      'Booking confirmed',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  PgButton(
                                    variant: PgButtonVariant.secondary,
                                    onPressed: () => s.toast(
                                      'Booking confirmed · player notified',
                                    ),
                                    child: const Text('Show toast'),
                                  ),
                                  PgButton(
                                    variant: PgButtonVariant.secondary,
                                    onPressed: () => showPgDialog(
                                      context: context,
                                      title: 'Cancel this booking?',
                                      body:
                                          'Atlas Football · Today at 20:00. The slot will be released.',
                                      confirmLabel: 'Yes, cancel',
                                      tone: PgButtonVariant.danger,
                                      onConfirm: () => s.toast(
                                        'Booking cancelled',
                                        ToastTone.info,
                                      ),
                                    ),
                                    child: const Text('Open dialog'),
                                  ),
                                  PgButton(
                                    variant: PgButtonVariant.secondary,
                                    onPressed: () => showPgSheet(
                                      context: context,
                                      title: 'Filters',
                                      builder: (_) => const Padding(
                                        padding: EdgeInsets.only(bottom: 24),
                                        child: Text(
                                          'Bottom sheets host filters, quick actions and detail previews on mobile.',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ),
                                    ),
                                    child: const Text('Open bottom sheet'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        _Block(
                          title: 'Navigation',
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.ink,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: AppColors.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                TopBar(
                                  title: const Text('Booking details'),
                                  subtitle: 'PG-7K7KB1',
                                  onBack: () {},
                                ),
                                const SizedBox(height: 80),
                                PgTabBar<String>(
                                  value: _tab,
                                  onChanged: (v) => setState(() => _tab = v),
                                  items: const [
                                    PgTabItem(
                                      value: 'home',
                                      label: 'Home',
                                      icon: LucideIcons.house,
                                    ),
                                    PgTabItem(
                                      value: 'explore',
                                      label: 'Explore',
                                      icon: LucideIcons.compass,
                                    ),
                                    PgTabItem(
                                      value: 'bookings',
                                      label: 'Bookings',
                                      icon: LucideIcons.calendarDays,
                                      badge: 1,
                                    ),
                                    PgTabItem(
                                      value: 'saved',
                                      label: 'Saved',
                                      icon: LucideIcons.heart,
                                    ),
                                    PgTabItem(
                                      value: 'profile',
                                      label: 'Profile',
                                      icon: LucideIcons.user,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Toaster(),
          ],
        ),
      ),
    );
  }

  Widget _typeRow(String label, String sample, TextStyle style,
      {bool isLast = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 6),
          Text(sample, style: style),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: AppColors.fg,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
