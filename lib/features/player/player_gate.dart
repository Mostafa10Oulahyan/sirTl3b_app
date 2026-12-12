import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';

enum _GatePhase { splash, onboarding, auth }

class PlayerGate extends StatefulWidget {
  const PlayerGate({super.key});

  @override
  State<PlayerGate> createState() => _PlayerGateState();
}

class _PlayerGateState extends State<PlayerGate> {
  _GatePhase _phase = _GatePhase.splash;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1900), () {
      if (mounted && _phase == _GatePhase.splash) {
        setState(() => _phase = _GatePhase.onboarding);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_phase) {
      _GatePhase.splash => _Splash(
          onDone: () => setState(() => _phase = _GatePhase.onboarding),
        ),
      _GatePhase.onboarding => _Onboarding(
          onDone: () => setState(() => _phase = _GatePhase.auth),
        ),
      _GatePhase.auth => const _Auth(),
    };
  }
}

class _Splash extends StatefulWidget {
  const _Splash({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> with SingleTickerProviderStateMixin {
  late final AnimationController _barCtrl;

  @override
  void initState() {
    super.initState();
    _barCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();
  }

  @override
  void dispose() {
    _barCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onDone,
      child: ColoredBox(
        color: AppColors.ink,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: 0.35,
              child: Image.asset(AppImages.ball, fit: BoxFit.cover),
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.ink,
                    AppColors.ink.withValues(alpha: 0.4),
                    AppColors.ink,
                  ],
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  SecondaryLogo(height: 152),
                  SizedBox(height: 12),
                  Text(
                    'SIR TL3B',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 4.5,
                      color: AppColors.lime,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Book. Play. Repeat.',
                    style: TextStyle(fontSize: 14, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 56,
              child: Center(
                child: Container(
                  width: 96,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  clipBehavior: Clip.antiAlias,
                  alignment: Alignment.centerLeft,
                  child: AnimatedBuilder(
                    animation: _barCtrl,
                    builder: (_, _) => FractionallySizedBox(
                      widthFactor: _barCtrl.value,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Text(
                'Made in Morocco',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideData {
  const _SlideData(this.img, this.eyebrow, this.title, this.body);
  final String img;
  final String eyebrow;
  final String title;
  final String body;
}

const _slides = [
  _SlideData(
    AppImages.tangier,
    'Discover',
    'Find pitches\nnear you.',
    'Explore 300+ verified football pitches across Casablanca, Rabat, Marrakech, Tangier and Tetouan.',
  ),
  _SlideData(
    AppImages.casablanca,
    'Book',
    'Book in\nseconds.',
    'Live availability, transparent prices in DH, and instant requests. Pay cash at the venue.',
  ),
  _SlideData(
    AppImages.action,
    'Play',
    'Play with\nyour people.',
    'Track your matches, earn achievements and never spend another evening searching for a pitch.',
  ),
];

class _Onboarding extends StatefulWidget {
  const _Onboarding({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<_Onboarding> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final s = _slides[_i];
    return ColoredBox(
      color: AppColors.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 58,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(s.img, fit: BoxFit.cover, key: ValueKey(_i)),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.ink.withValues(alpha: 0.3),
                        Colors.transparent,
                        AppColors.ink,
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  top: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Logo(size: 24),
                      GestureDetector(
                        onTap: widget.onDone,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.ink.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.fg,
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
          Expanded(
            flex: 42,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '0${_i + 1} · ${s.eyebrow.toUpperCase()}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2.16,
                              color: AppColors.lime,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.title,
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w600,
                              height: 1.05,
                              letterSpacing: -0.6,
                              color: AppColors.fg,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.body,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          for (int k = 0; k < _slides.length; k++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.only(right: 6),
                              height: 6,
                              width: k == _i ? 28 : 6,
                              decoration: BoxDecoration(
                                color: k == _i
                                    ? AppColors.lime
                                    : Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                        ],
                      ),
                      PgButton(
                        size: PgButtonSize.lg,
                        iconRight: LucideIcons.arrowRight,
                        onPressed: () {
                          if (_i < 2) {
                            setState(() => _i++);
                          } else {
                            widget.onDone();
                          }
                        },
                        child: Text(_i < 2 ? 'Next' : 'Get started'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _AuthMode { signin, signup, otp, forgot, sent }

class _Auth extends StatefulWidget {
  const _Auth();

  @override
  State<_Auth> createState() => _AuthState();
}

class _AuthState extends State<_Auth> {
  _AuthMode _mode = _AuthMode.signin;
  String _method = 'phone';
  String _phone = '661 23 45 78';
  late String _email;
  String _pw = 'playground24';
  bool _showPw = false;
  String _name = '';
  String _city = 'Casablanca';
  String _otp = '';
  bool _loading = false;
  String _err = '';
  final _otpCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _email = context.read<AppStore>().profile.email;
  }

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  bool get _phoneOk => _phone.replaceAll(RegExp(r'\D'), '').length == 9;

  void _wait(VoidCallback fn) {
    setState(() => _loading = true);
    Timer(const Duration(milliseconds: 850), () {
      if (!mounted) return;
      setState(() => _loading = false);
      fn();
    });
  }

  void _finish() {
    final s = context.read<AppStore>();
    s.setFlag(playerAuthed: true);
    final first = _name.trim().split(' ').first;
    s.toast('Welcome${_name.trim().isNotEmpty ? ', $first' : ' back, Youssef'}');
  }

  Widget _header(String title, String sub, {VoidCallback? back}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.centerLeft,
          child: back != null
              ? PgIconButton(
                  icon: LucideIcons.chevronLeft,
                  label: 'Back',
                  onPressed: back,
                )
              : const Logo(size: 24),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                  letterSpacing: -0.5,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                sub,
                style: const TextStyle(fontSize: 15, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();

    if (_mode == _AuthMode.otp) {
      return Screen(
        children: [
          _header(
            'Verify your number',
            'Enter the 6-digit code sent to +212 $_phone',
            back: () => setState(() => _mode = _AuthMode.signin),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    Row(
                      children: [
                        for (int i = 0; i < 6; i++)
                          Expanded(
                            child: Container(
                              height: 56,
                              margin: EdgeInsets.only(right: i < 5 ? 8 : 0),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: i == _otp.length
                                      ? AppColors.lime
                                      : AppColors.line,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                i < _otp.length ? _otp[i] : '',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0,
                        child: TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          autofocus: true,
                          onChanged: (v) {
                            final digits = v.replaceAll(RegExp(r'\D'), '');
                            setState(() {
                              _otp = digits;
                              _err = '';
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                if (_err.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    _err,
                    style: const TextStyle(fontSize: 14, color: AppColors.bad),
                  ),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () {
                      _otpCtrl.text = '482913';
                      setState(() {
                        _otp = '482913';
                        _err = '';
                      });
                    },
                    child: RichText(
                      text: const TextSpan(
                        style: TextStyle(fontSize: 14, color: AppColors.muted),
                        children: [
                          TextSpan(text: 'Didn’t get it? '),
                          TextSpan(
                            text: 'Use demo code',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: AppColors.lime,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                PgButton(
                  full: true,
                  size: PgButtonSize.lg,
                  loading: _loading,
                  onPressed: () {
                    if (_otp.length == 6) {
                      _wait(_finish);
                    } else {
                      setState(() => _err = 'Enter all 6 digits of the code.');
                    }
                  },
                  child: const Text('Verify & continue'),
                ),
                const SizedBox(height: 16),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.shieldCheck,
                      size: 14,
                      color: AppColors.muted,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Your number is only shared with venues you book.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_mode == _AuthMode.forgot || _mode == _AuthMode.sent) {
      final isSent = _mode == _AuthMode.sent;
      return Screen(
        children: [
          _header(
            isSent ? 'Check your inbox' : 'Reset password',
            isSent
                ? 'We sent a reset link to $_email.'
                : 'Enter your email and we’ll send you a secure reset link.',
            back: () => setState(() => _mode = _AuthMode.signin),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: isSent
                ? PgCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const SuccessMark(size: 64),
                        const SizedBox(height: 20),
                        const Text(
                          'The link expires in 30 minutes.',
                          style: TextStyle(fontSize: 14, color: AppColors.muted),
                        ),
                        const SizedBox(height: 20),
                        PgButton(
                          full: true,
                          onPressed: () =>
                              setState(() => _mode = _AuthMode.signin),
                          child: const Text('Back to sign in'),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      Field(
                        label: 'Email',
                        icon: LucideIcons.mail,
                        value: _email,
                        onChanged: (v) => setState(() => _email = v),
                      ),
                      const SizedBox(height: 24),
                      PgButton(
                        full: true,
                        size: PgButtonSize.lg,
                        loading: _loading,
                        onPressed: () =>
                            _wait(() => setState(() => _mode = _AuthMode.sent)),
                        child: const Text('Send reset link'),
                      ),
                    ],
                  ),
          ),
        ],
      );
    }

    final signup = _mode == _AuthMode.signup;
    return Screen(
      children: [
        _header(
          signup ? 'Create your account' : 'Welcome back',
          signup
              ? 'One account to play — and to run your own pitch.'
              : 'Sign in to book your next match.',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!signup) ...[
                Segmented<String>(
                  value: _method,
                  onChanged: (v) => setState(() => _method = v),
                  options: const [
                    SegmentedOption(
                      value: 'phone',
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.smartphone, size: 15),
                          SizedBox(width: 6),
                          Text('Phone'),
                        ],
                      ),
                    ),
                    SegmentedOption(
                      value: 'email',
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.mail, size: 15),
                          SizedBox(width: 6),
                          Text('Email'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (signup) ...[
                Field(
                  label: 'Full name',
                  icon: LucideIcons.user,
                  placeholder: 'e.g. Youssef Benali',
                  value: _name,
                  onChanged: (v) => setState(() => _name = v),
                ),
                const SizedBox(height: 16),
              ],
              if (signup || _method == 'phone') ...[
                Text(
                  'Phone number',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.fg.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _err.isNotEmpty && !_phoneOk
                          ? AppColors.bad.withValues(alpha: 0.6)
                          : AppColors.line,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        height: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            right: BorderSide(color: AppColors.line),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFC1272D),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: const Text(
                                'MA',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              '+212',
                              style: TextStyle(
                                fontSize: 15,
                                color: AppColors.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TextFormField(
                          initialValue: _phone,
                          keyboardType: TextInputType.phone,
                          onChanged: (v) => setState(() {
                            _phone = v;
                            _err = '';
                          }),
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.fg,
                          ),
                          decoration: InputDecoration(
                            hintText: '6XX XX XX XX',
                            hintStyle: TextStyle(
                              fontSize: 15,
                              color: AppColors.muted.withValues(alpha: 0.7),
                            ),
                            border: InputBorder.none,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_err.isNotEmpty && !_phoneOk) ...[
                  const SizedBox(height: 6),
                  Text(
                    _err,
                    style: const TextStyle(fontSize: 12, color: AppColors.bad),
                  ),
                ],
                const SizedBox(height: 16),
              ],
              if (signup || _method == 'email') ...[
                Field(
                  label: 'Email',
                  icon: LucideIcons.mail,
                  keyboardType: TextInputType.emailAddress,
                  value: _email,
                  onChanged: (v) => setState(() => _email = v),
                ),
                const SizedBox(height: 16),
                Text(
                  'Password',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.fg.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.lock,
                        size: 18,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          initialValue: _pw,
                          obscureText: !_showPw,
                          onChanged: (v) => setState(() => _pw = v),
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.fg,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _showPw = !_showPw),
                        child: Icon(
                          _showPw ? LucideIcons.eyeOff : LucideIcons.eye,
                          size: 18,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!signup) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      onTap: () => setState(() => _mode = _AuthMode.forgot),
                      child: const Text(
                        'Forgot password?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.lime,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
              ],
              if (signup) ...[
                PgSelect(
                  label: 'City',
                  value: _city,
                  onChanged: (v) => setState(() => _city = v),
                  options: cities,
                ),
                const SizedBox(height: 16),
              ],
              PgButton(
                full: true,
                size: PgButtonSize.lg,
                loading: _loading,
                onPressed: () {
                  if ((signup || _method == 'phone') && !_phoneOk) {
                    setState(
                      () => _err =
                          'Enter a valid Moroccan mobile number (9 digits).',
                    );
                    return;
                  }
                  if (signup && _name.trim().length < 3) {
                    s.toast('Please enter your full name', ToastTone.error);
                    return;
                  }
                  if (signup) {
                    s.setProfile(
                      s.profile.copyWith(name: _name.trim(), city: _city),
                    );
                  }
                  _wait(
                    () => (signup || _method == 'phone')
                        ? setState(() => _mode = _AuthMode.otp)
                        : _finish(),
                  );
                },
                child: Text(
                  signup
                      ? 'Create account'
                      : _method == 'phone'
                          ? 'Send verification code'
                          : 'Sign in',
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: Divider(color: AppColors.line)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'or',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ),
                  Expanded(child: Divider(color: AppColors.line)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: PgButton(
                      full: true,
                      variant: PgButtonVariant.secondary,
                      onPressed: () => _wait(_finish),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'G',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          SizedBox(width: 8),
                          Text('Google'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PgButton(
                      full: true,
                      variant: PgButtonVariant.secondary,
                      icon: LucideIcons.smartphone,
                      onPressed: () => _wait(_finish),
                      child: const Text('Apple'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Center(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _mode = signup ? _AuthMode.signin : _AuthMode.signup;
                    _err = '';
                  }),
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.muted,
                      ),
                      children: [
                        TextSpan(
                          text: signup
                              ? 'Already have an account? '
                              : 'New to SIR TL3B? ',
                        ),
                        TextSpan(
                          text: signup ? 'Sign in' : 'Create account',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.lime,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
