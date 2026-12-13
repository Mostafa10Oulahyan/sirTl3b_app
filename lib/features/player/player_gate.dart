import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/auth/clerk_auth_service.dart';
import '../../core/env/env.dart';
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
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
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

enum _AuthMode { signin, signup, verifyGate, otpPhone, otpEmail, forgot, sent }

class _Auth extends StatefulWidget {
  const _Auth();

  @override
  State<_Auth> createState() => _AuthState();
}

class _AuthState extends State<_Auth> {
  _AuthMode _mode = _AuthMode.signin;
  String _method = 'phone';
  String _phone = '+212 661 23 45 78';
  late String _email;
  String _pw = 'playground24';
  bool _showPw = false;
  String _name = '';
  String _city = 'Casablanca';
  String _otp = '';
  bool _loading = false;
  String _err = '';
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  final _otpCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _email = context.read<AppStore>().profile.email;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _otpCtrl.dispose();
    super.dispose();
  }

  String? get _normalizedPhone => ClerkPhoneValidator.normalizeE164(
        _phone,
        defaultCountryCode: Env.defaultPhoneCountryCode,
      );

  bool get _phoneOk => _normalizedPhone != null;

  void _startResendCooldown([int? seconds]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds ?? Env.otpResendSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        t.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
  }

  void _completeIfAccessAllowed(ClerkAuthUser user) {
    final s = context.read<AppStore>();
    if (!user.canAccessApp) {
      // Enforce 2x2 Account Access Policy: at least Email OR Phone must be verified!
      setState(() {
        _err = '';
        _otp = '';
        _otpCtrl.clear();
        _mode = _AuthMode.verifyGate;
      });
      return;
    }

    s.setProfile(
      s.profile.copyWith(
        clerkUserId: user.clerkUserId,
        name: user.displayName ?? (_name.trim().isNotEmpty ? _name.trim() : s.profile.name),
        email: user.email ?? s.profile.email,
        phone: user.phoneNumber ?? s.profile.phone,
        emailVerified: user.emailVerified,
        phoneVerified: user.phoneVerified,
        city: _city,
      ),
    );
    s.setFlag(playerAuthed: true);
    final first = (user.displayName ?? s.profile.name).trim().split(' ').first;
    s.toast('Welcome, $first');
  }

  Future<void> _handleSendPhoneOtp() async {
    final clerkAuth = context.read<ClerkAuthService>();
    final e164 = _normalizedPhone;
    if (e164 == null) {
      setState(() {
        _err = 'Enter a valid E.164 phone number (e.g. +212 661 23 45 78).';
      });
      return;
    }

    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      await clerkAuth.requestPhoneOtp(phoneNumber: e164);
      if (!mounted) return;
      _otpCtrl.clear();
      _startResendCooldown();
      setState(() {
        _otp = '';
        _mode = _AuthMode.otpPhone;
      });
    } on ClerkAuthException catch (e) {
      if (!mounted) return;
      if (e.retryAfterSeconds != null) {
        _startResendCooldown(e.retryAfterSeconds);
      }
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleSendEmailOtp() async {
    final clerkAuth = context.read<ClerkAuthService>();
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      await clerkAuth.requestEmailVerification(email: _email.trim());
      if (!mounted) return;
      _otpCtrl.clear();
      _startResendCooldown();
      setState(() {
        _otp = '';
        _mode = _AuthMode.otpEmail;
      });
    } on ClerkAuthException catch (e) {
      if (!mounted) return;
      if (e.retryAfterSeconds != null) {
        _startResendCooldown(e.retryAfterSeconds);
      }
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleVerifyOtp({required bool isPhone}) async {
    if (_otp.length != Env.otpLength) {
      setState(() => _err = 'Enter all ${Env.otpLength} digits of the code.');
      return;
    }

    final clerkAuth = context.read<ClerkAuthService>();
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final user = isPhone
          ? await clerkAuth.verifyPhoneOtp(
              phoneNumber: _normalizedPhone ?? _phone,
              code: _otp,
            )
          : await clerkAuth.verifyEmailOtp(
              code: _otp,
              email: _email.trim(),
            );
      if (!mounted) return;
      _completeIfAccessAllowed(user);
    } on ClerkAuthException catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handlePrimarySubmit() async {
    final s = context.read<AppStore>();
    final clerkAuth = context.read<ClerkAuthService>();
    final signup = _mode == _AuthMode.signup;

    if (!signup && _method == 'phone') {
      await _handleSendPhoneOtp();
      return;
    }

    if (signup) {
      if (_name.trim().length < 2) {
        s.toast('Please enter your full name', ToastTone.error);
        return;
      }
      if (_phone.trim().isNotEmpty && !_phoneOk) {
        setState(() {
          _err = 'Enter a valid international E.164 phone number (e.g. +212612345678).';
        });
        return;
      }
    }

    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final user = signup
          ? await clerkAuth.registerWithEmailPassword(
              email: _email.trim(),
              password: _pw,
              displayName: _name.trim(),
              phoneNumber: _phone.trim().isEmpty ? null : _normalizedPhone,
            )
          : await clerkAuth.signInWithEmailPassword(
              email: _email.trim(),
              password: _pw,
            );
      if (!mounted) return;
      _completeIfAccessAllowed(user);
    } on ClerkAuthException catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final clerkAuth = context.read<ClerkAuthService>();
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final user = await clerkAuth.signInWithGoogle(
        mockEmail: _email.trim().isNotEmpty ? _email.trim() : null,
        mockDisplayName: _name.trim().isNotEmpty ? _name.trim() : null,
      );
      if (!mounted) return;
      _completeIfAccessAllowed(user);
    } on ClerkAuthException catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
    final clerkAuth = context.watch<ClerkAuthService>();

    if (_mode == _AuthMode.verifyGate) {
      final u = clerkAuth.user;
      return Screen(
        children: [
          _header(
            'Verify a contact method',
            'Verify either your email address or your phone number (via Clerk + Twilio SMS) to unlock SIR TL3B.',
            back: () async {
              await clerkAuth.signOut();
              if (!mounted) return;
              setState(() => _mode = _AuthMode.signin);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PgCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            LucideIcons.shieldAlert,
                            size: 18,
                            color: AppColors.lime,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Account verification required',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Email (${u?.email ?? _email}) and phone (${u?.phoneNumber ?? _normalizedPhone ?? 'not added'}) are currently unverified. Verify at least one to continue.',
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (Env.authEmailOtpEnabled) ...[
                  PgButton(
                    full: true,
                    size: PgButtonSize.lg,
                    icon: LucideIcons.mailCheck,
                    loading: _loading,
                    onPressed: _handleSendEmailOtp,
                    child: Text('Send email code to ${u?.email ?? _email}'),
                  ),
                  const SizedBox(height: 14),
                ],
                if (Env.authPhoneOtpEnabled) ...[
                  Field(
                    label: 'Phone number (international E.164)',
                    icon: LucideIcons.smartphone,
                    placeholder: '+212 661 23 45 78',
                    value: _phone,
                    onChanged: (v) => setState(() {
                      _phone = v;
                      _err = '';
                    }),
                  ),
                  const SizedBox(height: 12),
                  PgButton(
                    full: true,
                    variant: PgButtonVariant.secondary,
                    size: PgButtonSize.lg,
                    icon: LucideIcons.messageSquareCode,
                    loading: _loading,
                    onPressed: _handleSendPhoneOtp,
                    child: const Text('Send SMS OTP via Clerk + Twilio'),
                  ),
                ],
                if (_err.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    _err,
                    style: const TextStyle(fontSize: 13, color: AppColors.bad),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    if (_mode == _AuthMode.otpPhone || _mode == _AuthMode.otpEmail) {
      final isPhone = _mode == _AuthMode.otpPhone;
      final targetLabel =
          isPhone ? (_normalizedPhone ?? _phone) : _email.trim();
      final codeLen = Env.otpLength;

      return Screen(
        children: [
          _header(
            isPhone ? 'Verify your phone' : 'Verify your email',
            'Enter the $codeLen-digit Clerk verification code sent to $targetLabel',
            back: () => setState(
              () => _mode = clerkAuth.isSignedIn && !clerkAuth.canAccessProtectedApp
                  ? _AuthMode.verifyGate
                  : _AuthMode.signin,
            ),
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
                        for (int i = 0; i < codeLen; i++)
                          Expanded(
                            child: Container(
                              height: 56,
                              margin: EdgeInsets.only(
                                right: i < codeLen - 1 ? 8 : 0,
                              ),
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
                          maxLength: codeLen,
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: _resendCooldown > 0 || _loading
                          ? null
                          : () => isPhone
                              ? _handleSendPhoneOtp()
                              : _handleSendEmailOtp(),
                      child: Text(
                        _resendCooldown > 0
                            ? 'Resend available in ${_resendCooldown}s'
                            : 'Resend code',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: _resendCooldown > 0
                              ? AppColors.muted
                              : AppColors.lime,
                        ),
                      ),
                    ),
                    if (!clerkAuth.isLiveClerkConfigured)
                      GestureDetector(
                        onTap: () {
                          _otpCtrl.text = '482913';
                          setState(() {
                            _otp = '482913';
                            _err = '';
                          });
                        },
                        child: const Text(
                          'Use dev test code',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 32),
                PgButton(
                  full: true,
                  size: PgButtonSize.lg,
                  loading: _loading,
                  onPressed: () => _handleVerifyOtp(isPhone: isPhone),
                  child: const Text('Verify & continue'),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      LucideIcons.shieldCheck,
                      size: 14,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPhone
                          ? 'Secured by Clerk · SMS delivered via Twilio'
                          : 'Secured by Clerk identity verification',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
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

    if (_mode == _AuthMode.forgot || _mode == _AuthMode.sent) {
      final isSent = _mode == _AuthMode.sent;
      return Screen(
        children: [
          _header(
            isSent ? 'Check your inbox' : 'Reset password',
            isSent
                ? 'Clerk sent a password recovery code to $_email.'
                : 'Enter your email and Clerk will send a secure reset code.',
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
                          'The recovery code expires in 15 minutes.',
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
                        onPressed: () => setState(() => _mode = _AuthMode.sent),
                        child: const Text('Send reset code'),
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
              ? 'One Clerk identity to play — and to run your own pitch.'
              : 'Sign in with Clerk to book your next match.',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!signup) ...[
                Segmented<String>(
                  value: _method,
                  onChanged: (v) => setState(() {
                    _method = v;
                    _err = '';
                  }),
                  options: [
                    if (Env.authPhoneOtpEnabled)
                      const SegmentedOption(
                        value: 'phone',
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.smartphone, size: 15),
                            SizedBox(width: 6),
                            Text('Phone OTP'),
                          ],
                        ),
                      ),
                    if (Env.authEmailPasswordEnabled)
                      const SegmentedOption(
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
                Field(
                  label: signup
                      ? 'Phone number (optional · E.164, e.g. +212612345678)'
                      : 'Phone number (E.164 · Morocco +212 or international)',
                  icon: LucideIcons.smartphone,
                  keyboardType: TextInputType.phone,
                  placeholder: '+212 661 23 45 78',
                  value: _phone,
                  onChanged: (v) => setState(() {
                    _phone = v;
                    _err = '';
                  }),
                ),
                const SizedBox(height: 16),
              ],
              if (signup || _method == 'email') ...[
                Field(
                  label: 'Email',
                  icon: LucideIcons.mail,
                  keyboardType: TextInputType.emailAddress,
                  value: _email,
                  onChanged: (v) => setState(() {
                    _email = v;
                    _err = '';
                  }),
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
                          onChanged: (v) => setState(() {
                            _pw = v;
                            _err = '';
                          }),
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
              if (_err.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _err,
                    style: const TextStyle(fontSize: 13, color: AppColors.bad),
                  ),
                ),
              ],
              PgButton(
                full: true,
                size: PgButtonSize.lg,
                loading: _loading,
                onPressed: _handlePrimarySubmit,
                child: Text(
                  signup
                      ? 'Create account'
                      : _method == 'phone'
                          ? 'Send SMS OTP'
                          : 'Sign in',
                ),
              ),
              if (Env.authGoogleEnabled) ...[
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Expanded(child: Divider(color: AppColors.line)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'or continue with',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ),
                    Expanded(child: Divider(color: AppColors.line)),
                  ],
                ),
                const SizedBox(height: 16),
                PgButton(
                  full: true,
                  variant: PgButtonVariant.secondary,
                  loading: _loading,
                  onPressed: _handleGoogleSignIn,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'G',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(width: 8),
                      Text('Continue with Google'),
                    ],
                  ),
                ),
              ],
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
