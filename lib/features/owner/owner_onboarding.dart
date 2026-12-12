import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';

enum _OnbPhase { welcome, register, setup, plans, creating, ready }

class OwnerOnboarding extends StatefulWidget {
  const OwnerOnboarding({super.key});

  @override
  State<OwnerOnboarding> createState() => _OwnerOnboardingState();
}

class _OwnerOnboardingState extends State<OwnerOnboarding> {
  _OnbPhase _phase = _OnbPhase.welcome;
  int _step = 1;
  String _name = '';
  String _type = 'Sports complex';
  String _count = '2';
  late String _owner;
  late String _phone;
  late String _email;
  String _cin = '';
  String _city = 'Casablanca';
  String _address = '';
  PlanSelection _planSel = const PlanSelection(
    id: PlanId.pro,
    billing: BillingCycle.monthly,
  );
  int _progress = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppStore>().profile;
    _owner = p.name;
    _phone = p.phone;
    _email = p.email;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCreating() {
    _timer?.cancel();
    setState(() {
      _progress = 0;
      _phase = _OnbPhase.creating;
    });
    _timer = Timer.periodic(const Duration(milliseconds: 700), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_progress >= 3) {
        t.cancel();
        Timer(const Duration(milliseconds: 500), () {
          if (mounted) setState(() => _phase = _OnbPhase.ready);
        });
      } else {
        setState(() => _progress++);
      }
    });
  }

  void _finish(String target) {
    final s = context.read<AppStore>();
    final b = s.business;
    s.setBusiness(b.copyWith(
      name: _name.trim().isNotEmpty ? _name.trim() : b.name,
      city: _city,
      address: _address.trim().isNotEmpty ? _address.trim() : b.address,
      phone: _phone,
    ));
    s.setPlan(_planSel.id, _planSel.billing);
    s.setFlag(ownerOnboarded: true);
    s.go(Role.owner, target);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();

    if (_phase == _OnbPhase.welcome) {
      return Screen(
        children: [
          SizedBox(
            height: 330,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(AppImages.aerial, fit: BoxFit.cover),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.ink.withValues(alpha: 0.4),
                        AppColors.ink,
                      ],
                    ),
                  ),
                ),
                const Positioned(left: 20, top: 20, child: Logo(size: 24)),
                const Positioned(
                  left: 24,
                  right: 24,
                  bottom: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Tag(
                            tone: TagTone.lime,
                            child: Text('For pitch owners'),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Run your pitches\nfrom your pocket.',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                          height: 1.05,
                          letterSpacing: -0.6,
                          color: AppColors.fg,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _benefit(
                  LucideIcons.inbox,
                  'Accept bookings 24/7',
                  'Requests from thousands of players across Morocco.',
                ),
                const SizedBox(height: 12),
                _benefit(
                  LucideIcons.calendarDays,
                  'One live calendar',
                  'App bookings, walk-ins and maintenance in one place.',
                ),
                const SizedBox(height: 12),
                _benefit(
                  LucideIcons.chartColumn,
                  'Know your numbers',
                  'Revenue, occupancy and peak hours at a glance.',
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      Avatar(name: s.profile.name, size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                            children: [
                              const TextSpan(text: 'Signed in as '),
                              TextSpan(
                                text: s.profile.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.fg,
                                ),
                              ),
                              const TextSpan(
                                text: '. Your player profile stays separate.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                PgButton(
                  full: true,
                  size: PgButtonSize.lg,
                  iconRight: LucideIcons.arrowRight,
                  onPressed: () => setState(() => _phase = _OnbPhase.register),
                  child: const Text('Register my business'),
                ),
                const SizedBox(height: 4),
                PgButton(
                  full: true,
                  variant: PgButtonVariant.ghost,
                  onPressed: () {
                    s.setFlag(ownerOnboarded: true);
                    s.toast('Welcome back to Atlas Sports Group');
                  },
                  child: const Text('Open demo business · Atlas Sports Group'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_phase == _OnbPhase.register) {
      return Screen(
        footer: Footer(
          child: PgButton(
            full: true,
            size: PgButtonSize.lg,
            onPressed: (_owner.isEmpty || _phone.isEmpty)
                ? null
                : () => setState(() => _phase = _OnbPhase.setup),
            child: const Text('Continue'),
          ),
        ),
        children: [
          TopBar(
            onBack: () => setState(() => _phase = _OnbPhase.welcome),
            title: const Text('Owner registration'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'We’ll use your existing SIR TL3B account. Confirm your owner details.',
                  style: TextStyle(fontSize: 15, color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                Field(
                  label: 'Full name',
                  icon: LucideIcons.user,
                  value: _owner,
                  onChanged: (v) => setState(() => _owner = v),
                ),
                const SizedBox(height: 16),
                Field(
                  label: 'Mobile number',
                  icon: LucideIcons.phone,
                  value: _phone,
                  onChanged: (v) => setState(() => _phone = v),
                  hint: 'Booking alerts are sent by SMS to this number.',
                ),
                const SizedBox(height: 16),
                Field(
                  label: 'Business email',
                  value: _email,
                  onChanged: (v) => setState(() => _email = v),
                ),
                const SizedBox(height: 16),
                Field(
                  label: 'CIN (national ID) · optional',
                  placeholder: 'e.g. BK123456',
                  value: _cin,
                  onChanged: (v) => setState(() => _cin = v),
                  hint: 'Speeds up the verification badge on your listing.',
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_phase == _OnbPhase.setup) {
      final disabled = (_step == 1 && _name.trim().length < 2) ||
          (_step == 3 && _address.trim().length < 3);
      return Screen(
        footer: Footer(
          child: PgButton(
            full: true,
            size: PgButtonSize.lg,
            onPressed: disabled
                ? null
                : () {
                    if (_step < 3) {
                      setState(() => _step++);
                    } else {
                      setState(() => _phase = _OnbPhase.plans);
                    }
                  },
            child: Text(_step < 3 ? 'Next' : 'Choose a plan'),
          ),
        ),
        children: [
          TopBar(
            onBack: () {
              if (_step > 1) {
                setState(() => _step--);
              } else {
                setState(() => _phase = _OnbPhase.register);
              }
            },
            title: const Text('Business setup'),
            subtitle: 'Step $_step of 3',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                for (int i = 1; i <= 3; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                      decoration: BoxDecoration(
                        color: i <= _step
                            ? AppColors.lime
                            : Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_step == 1) ...[
                  const Text(
                    'Tell us about your business',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Field(
                    label: 'Business name',
                    icon: LucideIcons.store,
                    placeholder: 'e.g. Atlas Sports Group',
                    value: _name,
                    onChanged: (v) => setState(() => _name = v),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Business type',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.fg.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in const [
                        'Single pitch',
                        'Sports complex',
                        'Academy',
                        'Hotel / club',
                      ])
                        PgChip(
                          active: _type == t,
                          onTap: () => setState(() => _type = t),
                          child: Text(t),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Number of pitches',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.fg.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.1,
                    children: [
                      for (final t in const ['1', '2', '3-5', '6+'])
                        PgChip(
                          active: _count == t,
                          onTap: () => setState(() => _count = t),
                          child: Text(t),
                        ),
                    ],
                  ),
                ],
                if (_step == 2) ...[
                  const Text(
                    'Owner information',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Field(
                    label: 'Legal representative',
                    icon: LucideIcons.user,
                    value: _owner,
                    onChanged: (v) => setState(() => _owner = v),
                  ),
                  const SizedBox(height: 16),
                  Field(
                    label: 'Business phone',
                    icon: LucideIcons.phone,
                    value: _phone,
                    onChanged: (v) => setState(() => _phone = v),
                  ),
                  const SizedBox(height: 16),
                  const Field(
                    label: 'ICE / RC number · optional',
                    placeholder: 'Company registration',
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.shieldCheck,
                          size: 18,
                          color: AppColors.lime,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Your details are only used for verification and are never shown to players.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_step == 3) ...[
                  const Text(
                    'Where are you located?',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(height: 16),
                  PgSelect(
                    label: 'City',
                    value: _city,
                    onChanged: (v) => setState(() => _city = v),
                    options: cities,
                  ),
                  const SizedBox(height: 16),
                  Field(
                    label: 'Address',
                    icon: LucideIcons.mapPin,
                    placeholder: 'Street, neighborhood',
                    value: _address,
                    onChanged: (v) => setState(() => _address = v),
                  ),
                  const SizedBox(height: 16),
                  const MiniMap(height: 160),
                  const SizedBox(height: 16),
                  PgButton(
                    variant: PgButtonVariant.outline,
                    full: true,
                    icon: LucideIcons.locate,
                    onPressed: () => setState(() {
                      _address = _city == 'Casablanca'
                          ? 'Bd de la Corniche, Ain Diab'
                          : 'Centre-ville, $_city';
                    }),
                    child: const Text('Use my current location'),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    if (_phase == _OnbPhase.plans) {
      return Screen(
        footer: Footer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PgButton(
                full: true,
                size: PgButtonSize.lg,
                onPressed: _startCreating,
                child: Text(
                  'Start 14-day free trial · ${planById(_planSel.id).name}',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'No card required. Cancel anytime during the trial.',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        children: [
          TopBar(
            onBack: () => setState(() => _phase = _OnbPhase.setup),
            title: const Text('Choose your plan'),
          ),
          PlansPicker(
            value: _planSel,
            onChanged: (v) => setState(() => _planSel = v),
          ),
        ],
      );
    }

    if (_phase == _OnbPhase.creating) {
      const steps = [
        'Creating business workspace',
        'Setting up calendar & slots',
        'Preparing marketplace listing',
      ];
      return ColoredBox(
        color: AppColors.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Logo(size: 56, word: false),
                const SizedBox(height: 32),
                const Text(
                  'Creating your workspace',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: AppColors.fg,
                  ),
                ),
                const SizedBox(height: 32),
                for (int i = 0; i < steps.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: i < _progress
                          ? AppColors.lime.withValues(alpha: 0.05)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: i < _progress
                            ? AppColors.lime.withValues(alpha: 0.25)
                            : AppColors.line,
                      ),
                    ),
                    child: Row(
                      children: [
                        if (i < _progress)
                          const Icon(
                            LucideIcons.circleCheck,
                            size: 20,
                            color: AppColors.lime,
                          )
                        else if (i == _progress)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.muted,
                            ),
                          )
                        else
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.line),
                            ),
                          ),
                        const SizedBox(width: 12),
                        Text(
                          steps[i],
                          style: TextStyle(
                            fontSize: 14,
                            color: i <= _progress
                                ? AppColors.fg
                                : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Screen(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
          child: Column(
            children: [
              const SuccessMark(),
              const SizedBox(height: 24),
              Text(
                '${_name.trim().isNotEmpty ? _name.trim() : 'Your business'} is ready',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${planById(_planSel.id).name} trial active. Add your first pitch to start receiving bookings.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: AppColors.muted),
              ),
              const SizedBox(height: 32),
              PgButton(
                full: true,
                size: PgButtonSize.lg,
                icon: LucideIcons.plus,
                onPressed: () => _finish('addPitch'),
                child: const Text('Add your first pitch'),
              ),
              const SizedBox(height: 4),
              PgButton(
                full: true,
                variant: PgButtonVariant.ghost,
                onPressed: () => _finish('dashboard'),
                child: const Text('Go to dashboard'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _benefit(IconData icon, String title, String body) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.forest,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 19, color: AppColors.lime),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              Text(
                body,
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PlansPicker extends StatelessWidget {
  const PlansPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.current,
  });

  final PlanSelection value;
  final ValueChanged<PlanSelection> onChanged;
  final PlanId? current;

  static const _rows = <(String, List<Object>)>[
    ('Pitches', ['1', '3', 'Unlimited']),
    ('Staff accounts', ['1', '5', 'Unlimited']),
    ('Marketplace listing', [true, true, true]),
    ('Calendar & walk-ins', [true, true, true]),
    ('Peak & dynamic pricing', [false, true, true]),
    ('Revenue analytics', [false, true, true]),
    ('Multi-venue', [false, false, true]),
    ('Priority support', [false, false, true]),
  ];

  @override
  Widget build(BuildContext context) {
    final yearly = value.billing == BillingCycle.yearly;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segmented<BillingCycle>(
            value: value.billing,
            onChanged: (b) => onChanged(PlanSelection(id: value.id, billing: b)),
            options: [
              const SegmentedOption(
                value: BillingCycle.monthly,
                label: Text('Monthly'),
              ),
              SegmentedOption(
                value: BillingCycle.yearly,
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Yearly '),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '2 MONTHS FREE',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final p in plansList) ...[
            GestureDetector(
              onTap: () => onChanged(
                PlanSelection(id: p.id, billing: value.billing),
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: value.id == p.id
                      ? AppColors.lime.withValues(alpha: 0.06)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: value.id == p.id ? AppColors.lime : AppColors.line,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                children: [
                                  Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  if (p.id == PlanId.pro)
                                    const Tag(
                                      tone: TagTone.lime,
                                      child: Text('Most popular'),
                                    ),
                                  if (current == p.id)
                                    const Tag(child: Text('Current')),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                p.tagline,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: value.id == p.id
                                ? AppColors.lime
                                : Colors.transparent,
                            border: Border.all(
                              width: 2,
                              color: value.id == p.id
                                  ? AppColors.lime
                                  : Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: value.id == p.id
                              ? const Icon(
                                  LucideIcons.check,
                                  size: 14,
                                  color: AppColors.ink,
                                )
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(color: AppColors.fg),
                        children: [
                          TextSpan(
                            text: yearly
                                ? '${NumberFormat('#,##0').format(yearlyPrice(p.monthly))} DH'
                                : '${p.monthly} DH',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.5,
                            ),
                          ),
                          TextSpan(
                            text: ' / ${yearly ? 'year' : 'month'}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (value.id == p.id) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.only(top: 12),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: AppColors.line)),
                        ),
                        child: Column(
                          children: [
                            for (final ft in p.features)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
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
                                        fontSize: 13,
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
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 16),
          const Text(
            'Compare plans',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.fg,
            ),
          ),
          const SizedBox(height: 12),
          PgCard(
            clip: true,
            child: Column(
              children: [
                Container(
                  color: Colors.white.withValues(alpha: 0.03),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: const Row(
                    children: [
                      Expanded(flex: 14, child: SizedBox()),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'Starter',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'Pro',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lime,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'Business',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                for (int rIdx = 0; rIdx < _rows.length; rIdx++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: rIdx == 0 ? AppColors.line : AppColors.line,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 14,
                          child: Text(
                            _rows[rIdx].$1,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        for (final val in _rows[rIdx].$2)
                          Expanded(
                            flex: 10,
                            child: Center(
                              child: val is String
                                  ? Text(
                                      val,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.fg,
                                      ),
                                    )
                                  : val == true
                                      ? const Icon(
                                          LucideIcons.circleCheck,
                                          size: 16,
                                          color: AppColors.lime,
                                        )
                                      : Text(
                                          '—',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.white
                                                .withValues(alpha: 0.2),
                                          ),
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
    );
  }
}
