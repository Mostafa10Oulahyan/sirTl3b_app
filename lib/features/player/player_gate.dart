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
    final clerkAuth = context.read<ClerkAuthService>();
    if (clerkAuth.returnedFromOAuthRedirect) {
      _phase = _GatePhase.auth;
      return;
    }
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
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;

  @override
  void initState() {
    super.initState();
    _barCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();
    _logoScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _barCtrl,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );
    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _barCtrl,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      ),
    );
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
              opacity: 0.28,
              child: Image.asset(AppImages.ball, fit: BoxFit.cover),
            ),
            // Stadium floodlight radial glow
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.25),
                  radius: 0.9,
                  colors: [
                    AppColors.lime.withValues(alpha: 0.16),
                    AppColors.forest.withValues(alpha: 0.32),
                    AppColors.ink.withValues(alpha: 0.96),
                  ],
                  stops: const [0.0, 0.42, 1.0],
                ),
              ),
            ),
            Center(
              child: FadeTransition(
                opacity: _logoFade,
                child: ScaleTransition(
                  scale: _logoScale,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.lime.withValues(alpha: 0.18),
                              blurRadius: 64,
                              spreadRadius: 12,
                            ),
                          ],
                        ),
                        child: const SecondaryLogo(height: 148),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lime.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.lime.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Text(
                          'SIR TL3B',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 4.2,
                            color: AppColors.lime,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Book. Play. Repeat.',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                          color: AppColors.fg,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 58,
              child: Center(
                child: Container(
                  width: 112,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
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
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.lime.withValues(alpha: 0.6),
                              blurRadius: 10,
                            ),
                          ],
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
                'MOROCCO · FOOTBALL PITCH MARKETPLACE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2.0,
                  color: AppColors.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideData {
  const _SlideData(
    this.img,
    this.eyebrow,
    this.title,
    this.body,
    this.chips,
  );
  final String img;
  final String eyebrow;
  final String title;
  final String body;
  final List<(IconData, String)> chips;
}

const _slides = [
  _SlideData(
    AppImages.tangier,
    'Discover',
    'Find pitches\nnear you.',
    'Explore verified football pitches across Morocco with live GPS map discovery and real availability.',
    [
      (LucideIcons.mapPin, 'Live GPS map'),
      (LucideIcons.sparkles, 'Verified venues'),
    ],
  ),
  _SlideData(
    AppImages.casablanca,
    'Book',
    'Book in\nseconds.',
    'Transparent pricing in MAD, real-time open slots, and instant QR + PIN check-in passes at the gate.',
    [
      (LucideIcons.zap, 'Live slots'),
      (LucideIcons.qrCode, 'QR + PIN pass'),
    ],
  ),
  _SlideData(
    AppImages.action,
    'Play',
    'Play with\nyour people.',
    'Track your matches, build your fair player reliability score, and unlock achievements every week.',
    [
      (LucideIcons.trophy, 'Achievements'),
      (LucideIcons.shieldCheck, 'Fair reliability'),
    ],
  ),
];

class _Onboarding extends StatefulWidget {
  const _Onboarding({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<_Onboarding> {
  final PageController _pageCtrl = PageController();
  int _i = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _next() {
    if (_i < _slides.length - 1) {
      _pageCtrl.animateToPage(
        _i + 1,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _slides[_i];
    return ColoredBox(
      color: AppColors.ink,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed swipeable stadium photography
          PageView.builder(
            controller: _pageCtrl,
            itemCount: _slides.length,
            onPageChanged: (idx) => setState(() => _i = idx),
            itemBuilder: (_, idx) => Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(_slides[idx].img, fit: BoxFit.cover),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.35, 0.68, 1.0],
                      colors: [
                        AppColors.ink.withValues(alpha: 0.65),
                        AppColors.ink.withValues(alpha: 0.15),
                        AppColors.ink.withValues(alpha: 0.88),
                        AppColors.ink,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Top floating bar
          Positioned(
            left: 20,
            right: 20,
            top: 20,
            child: SafeArea(
              bottom: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: const Logo(size: 20),
                  ),
                  Semantics(
                    button: true,
                    label: 'Skip onboarding',
                    child: GestureDetector(
                      onTap: widget.onDone,
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: 40,
                          minWidth: 64,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ink.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'Skip',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Glassmorphic bottom narrative card
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.lime.withValues(alpha: 0.18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: 36,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          child: Column(
                            key: ValueKey(_i),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lime.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color:
                                        AppColors.lime.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  '0${_i + 1} · ${s.eyebrow.toUpperCase()}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.8,
                                    color: AppColors.lime,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                s.title,
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  height: 1.06,
                                  letterSpacing: -0.7,
                                  color: AppColors.fg,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                s.body,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  height: 1.5,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final chip in s.chips)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.ink
                                            .withValues(alpha: 0.72),
                                        borderRadius:
                                            BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppColors.line,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            chip.$1,
                                            size: 13,
                                            color: AppColors.lime,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            chip.$2,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                for (int k = 0; k < _slides.length; k++)
                                  GestureDetector(
                                    onTap: () => _pageCtrl.animateToPage(
                                      k,
                                      duration:
                                          const Duration(milliseconds: 280),
                                      curve: Curves.easeOutCubic,
                                    ),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      margin: const EdgeInsets.only(right: 6),
                                      height: 6,
                                      width: k == _i ? 30 : 8,
                                      decoration: BoxDecoration(
                                        color: k == _i
                                            ? AppColors.lime
                                            : Colors.white
                                                .withValues(alpha: 0.22),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            PgButton(
                              size: PgButtonSize.lg,
                              iconRight: LucideIcons.arrowRight,
                              onPressed: _next,
                              child: Text(
                                _i < _slides.length - 1
                                    ? 'Next'
                                    : 'Get started',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _AuthMode { signin, signup, verifyEmailGate, verifyEmailCode, forgot, sent }

class _Auth extends StatefulWidget {
  const _Auth();

  @override
  State<_Auth> createState() => _AuthState();
}

class _AuthState extends State<_Auth> {
  _AuthMode _mode = _AuthMode.signin;
  late String _email;
  String _username = '';
  String _pw = '';
  bool _showPw = false;
  final String _name = '';
  String _verificationCode = '';
  String _resetCode = '';
  String _newPw = '';
  bool _showNewPw = false;
  bool _fromSignUp = false;
  bool _loading = false;
  String _err = '';
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  final _codeCtrl = TextEditingController();
  final _codeFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    _email = store.useMockData ? store.profile.email : '';
    final initialErr = context.read<ClerkAuthService>().consumeInitialAuthError();
    if (initialErr != null && initialErr.isNotEmpty) {
      _err = initialErr;
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeCtrl.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _startResendCooldown([int? seconds]) {
    _cooldownTimer?.cancel();
    setState(
      () => _resendCooldown = seconds ?? Env.emailVerificationResendSeconds,
    );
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
      // Enforce Email-Only Account Access Policy: Clerk email must be verified.
      setState(() {
        _err = '';
        _verificationCode = '';
        _codeCtrl.clear();
        _mode = _AuthMode.verifyEmailGate;
      });
      return;
    }

    final switchingAccount = s.profile.clerkUserId != null &&
        s.profile.clerkUserId!.isNotEmpty &&
        s.profile.clerkUserId != user.clerkUserId;
    if (switchingAccount && !s.useMockData) {
      s.clearSessionData();
    }

    s.setProfile(
      PlayerProfile(
        id: switchingAccount ? '' : s.profile.id,
        clerkUserId: user.clerkUserId,
        username: user.username ??
            (_username.trim().isNotEmpty ? _username.trim() : null),
        avatarUrl: user.avatarUrl ?? (switchingAccount ? null : s.profile.avatarUrl),
        name: user.displayName ?? (switchingAccount ? 'Player' : s.profile.name),
        email: user.email ?? '',
        emailVerified: user.emailVerified,
        city: switchingAccount ? '' : s.profile.city,
        position: switchingAccount ? 'Midfielder' : s.profile.position,
        bio: switchingAccount ? null : s.profile.bio,
        preferredFormat: switchingAccount ? null : s.profile.preferredFormat,
        visibility: switchingAccount ? 'public' : s.profile.visibility,
        locale: s.profile.locale,
      ),
    );
    final needsSetup = _fromSignUp;
    s.setFlag(
      playerAuthed: true,
      playerProfileCompleted: needsSetup ? false : null,
    );
    if (!needsSetup) {
      final first = (user.displayName ?? s.profile.name).trim().split(' ').first;
      s.toast('Welcome, $first');
    }
  }

  Future<void> _handleSendEmailCode() async {
    if (_loading) return;
    final clerkAuth = context.read<ClerkAuthService>();
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      await clerkAuth.requestEmailVerification(email: _email.trim());
      if (!mounted) return;
      _codeCtrl.clear();
      _startResendCooldown();
      setState(() {
        _verificationCode = '';
        _mode = _AuthMode.verifyEmailCode;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _codeFocus.requestFocus();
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

  Future<void> _handleVerifyEmailCode() async {
    if (_loading) return;
    final codeLen = Env.emailVerificationCodeLength;
    if (_verificationCode.length != codeLen) {
      setState(() => _err = 'Enter all $codeLen digits of the code.');
      return;
    }

    final clerkAuth = context.read<ClerkAuthService>();
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final user = await clerkAuth.verifyEmailCode(
        code: _verificationCode,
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

  Future<void> _handleRequestPasswordReset() async {
    if (_loading) return;
    final cleanEmail = _email.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      setState(() => _err = 'Enter a valid email address.');
      return;
    }
    final clerkAuth = context.read<ClerkAuthService>();
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      await clerkAuth.requestPasswordReset(email: cleanEmail);
      if (!mounted) return;
      _startResendCooldown();
      setState(() {
        _resetCode = '';
        _newPw = '';
        _err = '';
        _mode = _AuthMode.sent;
      });
    } on ClerkAuthException catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleConfirmPasswordReset() async {
    if (_loading) return;
    final codeLen = Env.emailVerificationCodeLength;
    final cleanCode = _resetCode.replaceAll(RegExp(r'\D'), '');
    if (cleanCode.length != codeLen) {
      setState(() => _err = 'Enter the $codeLen-digit recovery code.');
      return;
    }
    if (_newPw.length < 8) {
      setState(() => _err = 'Enter a new password (at least 8 characters).');
      return;
    }
    final clerkAuth = context.read<ClerkAuthService>();
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final user = await clerkAuth.confirmPasswordReset(
        code: cleanCode,
        newPassword: _newPw,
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
    if (_loading) return;
    final clerkAuth = context.read<ClerkAuthService>();
    final signup = _mode == _AuthMode.signup;
    final cleanEmail = _email.trim();
    final cleanUsername = _username.trim().replaceFirst(RegExp(r'^@+'), '');

    if (signup) {
      if (cleanUsername.length < 4 ||
          !RegExp(r'^[A-Za-z0-9_.-]+$').hasMatch(cleanUsername)) {
        setState(
          () => _err =
              'Enter a valid username (at least 4 characters: letters, numbers, _ or .).',
        );
        return;
      }
      if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
        setState(() => _err = 'Enter a valid email address.');
        return;
      }
    } else {
      if (cleanEmail.isEmpty || cleanEmail.length < 3) {
        setState(() => _err = 'Enter your email address or username.');
        return;
      }
    }
    if (_pw.isEmpty || (signup && _pw.length < 8)) {
      setState(
        () => _err = signup
            ? 'Password must be at least 8 characters.'
            : 'Enter your password.',
      );
      return;
    }

    if (signup) {
      _fromSignUp = true;
    } else {
      _fromSignUp = false;
    }
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final user = signup
          ? await clerkAuth.registerWithEmailPassword(
              email: cleanEmail,
              password: _pw,
              displayName: _name.trim().isNotEmpty ? _name.trim() : null,
              username: cleanUsername,
            )
          : await clerkAuth.signInWithEmailPassword(
              email: cleanEmail,
              password: _pw,
            );
      if (!mounted) return;
      if (signup && !user.canAccessApp && clerkAuth.isLiveClerkConfigured) {
        // Live Clerk backend already prepared & emailed Clerk's 6-digit
        // verification code; go straight to the code input screen.
        _codeCtrl.clear();
        _startResendCooldown();
        setState(() {
          _verificationCode = '';
          _err = '';
          _mode = _AuthMode.verifyEmailCode;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _codeFocus.requestFocus();
        });
      } else {
        _completeIfAccessAllowed(user);
      }
    } on ClerkAuthException catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_loading) return;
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

    if (_mode == _AuthMode.verifyEmailGate) {
      final u = clerkAuth.user;
      final targetEmail = u?.email ?? _email;
      return Screen(
        children: [
          _header(
            'Verify your email',
            'Verify your Clerk email address to unlock bookings and protected features in SIR TL3B.',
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
                              'Email verification required',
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
                        'Your email address ($targetEmail) is not verified yet. Send a verification code to activate your account.',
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
                if (Env.authEmailVerificationEnabled)
                  PgButton(
                    full: true,
                    size: PgButtonSize.lg,
                    icon: LucideIcons.mailCheck,
                    loading: _loading,
                    onPressed: _handleSendEmailCode,
                    child: Text('Send verification code to $targetEmail'),
                  ),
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

    if (_mode == _AuthMode.verifyEmailCode) {
      final targetLabel = _email.trim();
      final codeLen = Env.emailVerificationCodeLength;

      return Screen(
        children: [
          _header(
            'Check your email',
            'Enter the $codeLen-digit Clerk verification code sent to $targetLabel',
            back: () => setState(
              () => _mode =
                  clerkAuth.isSignedIn && !clerkAuth.canAccessProtectedApp
                      ? _AuthMode.verifyEmailGate
                      : _AuthMode.signin,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _codeFocus.requestFocus(),
                  child: Stack(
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
                                    color: i == _verificationCode.length
                                        ? AppColors.lime
                                        : AppColors.line,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  i < _verificationCode.length
                                      ? _verificationCode[i]
                                      : '',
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
                          opacity: 0.01,
                          child: TextField(
                            controller: _codeCtrl,
                            focusNode: _codeFocus,
                            keyboardType: TextInputType.number,
                            maxLength: codeLen,
                            autofocus: true,
                            enableInteractiveSelection: true,
                            onSubmitted: (_) => _handleVerifyEmailCode(),
                            onChanged: (v) {
                              final digits = v.replaceAll(RegExp(r'\D'), '');
                              final clipped = digits.length > codeLen
                                  ? digits.substring(0, codeLen)
                                  : digits;
                              if (clipped != _codeCtrl.text) {
                                _codeCtrl.value = TextEditingValue(
                                  text: clipped,
                                  selection: TextSelection.collapsed(
                                    offset: clipped.length,
                                  ),
                                );
                              }
                              setState(() {
                                _verificationCode = clipped;
                                _err = '';
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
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
                          : _handleSendEmailCode,
                      child: Text(
                        _resendCooldown > 0
                            ? 'Resend available in ${_resendCooldown}s'
                            : 'Resend email code',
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
                          _codeCtrl.text = '482913';
                          setState(() {
                            _verificationCode = '482913';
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
                  onPressed: _handleVerifyEmailCode,
                  child: const Text('Verify email & continue'),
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
                      'Secured by Clerk email verification',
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
                ? 'Enter the ${Env.emailVerificationCodeLength}-digit recovery code sent to ${_email.trim()} and choose a new password.'
                : 'Enter your email and Clerk will send a secure reset code.',
            back: () => setState(() {
              _err = '';
              _mode = isSent ? _AuthMode.forgot : _AuthMode.signin;
            }),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: isSent
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Field(
                        label: 'Recovery code',
                        icon: LucideIcons.keyRound,
                        placeholder:
                            '${Env.emailVerificationCodeLength}-digit code',
                        keyboardType: TextInputType.number,
                        maxLength: Env.emailVerificationCodeLength,
                        value: _resetCode,
                        onChanged: (v) => setState(() {
                          _resetCode = v.replaceAll(RegExp(r'\D'), '');
                          _err = '';
                        }),
                      ),
                      const SizedBox(height: 16),
                      Field(
                        label: 'New password',
                        icon: LucideIcons.lock,
                        placeholder: 'Create a new password',
                        obscureText: !_showNewPw,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        value: _newPw,
                        onChanged: (v) => setState(() {
                          _newPw = v;
                          _err = '';
                        }),
                        onSubmitted: (_) => _handleConfirmPasswordReset(),
                        suffix: GestureDetector(
                          onTap: () => setState(() => _showNewPw = !_showNewPw),
                          child: Icon(
                            _showNewPw ? LucideIcons.eyeOff : LucideIcons.eye,
                            size: 18,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      if (_err.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          _err,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.bad,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: _resendCooldown > 0 || _loading
                                ? null
                                : _handleRequestPasswordReset,
                            child: Text(
                              _resendCooldown > 0
                                  ? 'Resend available in ${_resendCooldown}s'
                                  : 'Resend reset code',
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
                              onTap: () => setState(() {
                                _resetCode = '482913';
                                _err = '';
                              }),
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
                      const SizedBox(height: 24),
                      PgButton(
                        full: true,
                        size: PgButtonSize.lg,
                        loading: _loading,
                        onPressed: _handleConfirmPasswordReset,
                        child: const Text('Reset password & sign in'),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Field(
                        label: 'Email',
                        icon: LucideIcons.mail,
                        placeholder: 'Enter your email address',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        value: _email,
                        onChanged: (v) => setState(() {
                          _email = v;
                          _err = '';
                        }),
                        onSubmitted: (_) => _handleRequestPasswordReset(),
                      ),
                      if (_err.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          _err,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.bad,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      PgButton(
                        full: true,
                        size: PgButtonSize.lg,
                        loading: _loading,
                        onPressed: _handleRequestPasswordReset,
                        child: const Text('Send reset code'),
                      ),
                    ],
                  ),
          ),
        ],
      );
    }

    final signup = _mode == _AuthMode.signup;

    Widget googleButton() => PgButton(
          full: true,
          size: PgButtonSize.lg,
          variant: PgButtonVariant.secondary,
          loading: _loading,
          onPressed: _handleGoogleSignIn,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _GoogleLogoIcon(size: 18),
              SizedBox(width: 10),
              Text('Continue with Google'),
            ],
          ),
        );

    const orDivider = Row(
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
    );

    return ColoredBox(
      color: AppColors.ink,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Stadium-night atmospheric radial glow
          Positioned(
            top: -120,
            left: -80,
            right: -80,
            height: 360,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.2),
                    radius: 0.9,
                    colors: [
                      AppColors.lime.withValues(alpha: 0.14),
                      AppColors.forest.withValues(alpha: 0.28),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Brand row + status badge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Logo(size: 26),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.sparkles,
                                  size: 12,
                                  color: AppColors.lime,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'MOROCCO',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.4,
                                    color: AppColors.fg,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      // Editorial heading
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Column(
                          key: ValueKey(signup),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              signup ? 'Create your account' : 'Welcome back',
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                                letterSpacing: -0.7,
                                color: AppColors.fg,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              signup
                                  ? 'Welcome! Please fill in the details to get started.'
                                  : 'Sign in with Clerk to book your next match.',
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.45,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      // Elevated dark glassmorphic auth card
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 32,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // On Sign Up, show Google OAuth at the top matching Clerk Sign-Up UI.
                            if (signup && Env.authGoogleEnabled) ...[
                              googleButton(),
                              const SizedBox(height: 16),
                              orDivider,
                              const SizedBox(height: 16),
                            ],
                            if (Env.authEmailPasswordEnabled) ...[
                              if (signup) ...[
                                Field(
                                  label: 'Username',
                                  icon: LucideIcons.atSign,
                                  placeholder: 'Choose a unique username',
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.username],
                                  value: _username,
                                  onChanged: (v) => setState(() {
                                    _username = v;
                                    _err = '';
                                  }),
                                ),
                                const SizedBox(height: 16),
                              ],
                              Field(
                                label: signup
                                    ? 'Email address'
                                    : 'Email or username',
                                icon: LucideIcons.mail,
                                placeholder: signup
                                    ? 'Enter your email address'
                                    : 'Enter your email or username',
                                keyboardType: signup
                                    ? TextInputType.emailAddress
                                    : TextInputType.text,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.email,
                                  AutofillHints.username,
                                ],
                                value: _email,
                                onChanged: (v) => setState(() {
                                  _email = v;
                                  _err = '';
                                }),
                              ),
                              const SizedBox(height: 16),
                              Field(
                                label: 'Password',
                                icon: LucideIcons.lock,
                                placeholder: signup
                                    ? 'Create a password'
                                    : 'Enter your password',
                                obscureText: !_showPw,
                                textInputAction: TextInputAction.done,
                                autofillHints: signup
                                    ? const [AutofillHints.newPassword]
                                    : const [AutofillHints.password],
                                value: _pw,
                                onChanged: (v) => setState(() {
                                  _pw = v;
                                  _err = '';
                                }),
                                onSubmitted: (_) {
                                  if (!_loading) _handlePrimarySubmit();
                                },
                                suffix: GestureDetector(
                                  onTap: () =>
                                      setState(() => _showPw = !_showPw),
                                  child: Icon(
                                    _showPw
                                        ? LucideIcons.eyeOff
                                        : LucideIcons.eye,
                                    size: 18,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                              if (!signup) ...[
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: GestureDetector(
                                    onTap: () => setState(
                                      () => _mode = _AuthMode.forgot,
                                    ),
                                    child: const Text(
                                      'Forgot password?',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.lime,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                            ],
                            if (_err.isNotEmpty) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.bad.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color:
                                        AppColors.bad.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.only(top: 1),
                                      child: Icon(
                                        LucideIcons.circleAlert,
                                        size: 16,
                                        color: AppColors.bad,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _err,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          height: 1.35,
                                          color: AppColors.bad,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            PgButton(
                              full: true,
                              size: PgButtonSize.lg,
                              iconRight: LucideIcons.arrowRight,
                              loading: _loading,
                              onPressed: _handlePrimarySubmit,
                              child: Text(signup ? 'Continue' : 'Sign in'),
                            ),
                            if (!signup && Env.authGoogleEnabled) ...[
                              const SizedBox(height: 16),
                              orDivider,
                              const SizedBox(height: 16),
                              googleButton(),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Center(
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _mode =
                                signup ? _AuthMode.signin : _AuthMode.signup;
                            _pw = '';
                            _err = '';
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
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
                      ),
                      const SizedBox(height: 14),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            size: 14,
                            color: AppColors.lime,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Secured by Clerk',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Crisp 4-color official Google "G" icon matching Clerk's social login button.
class _GoogleLogoIcon extends StatelessWidget {
  const _GoogleLogoIcon({this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.21;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      s - stroke,
      s - stroke,
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top-left arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);

    // Yellow left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.55, 1.18, false, paint);

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.85, false, paint);

    // Blue right arc
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.04, 0.80, false, paint);

    // Blue horizontal crossbar of the "G"
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final barHeight = stroke * 0.96;
    canvas.drawRect(
      Rect.fromLTWH(
        s * 0.50,
        (s - barHeight) / 2,
        s * 0.47,
        barHeight,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
