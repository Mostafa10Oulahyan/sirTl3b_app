import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sirtl3b_app/core/auth/clerk_auth_service.dart';
import 'package:sirtl3b_app/core/env/env.dart';
import 'package:sirtl3b_app/core/theme/app_theme.dart';
import 'package:sirtl3b_app/core/utils/format.dart';
import 'package:sirtl3b_app/data/models.dart';
import 'package:sirtl3b_app/features/player/player_app.dart';
import 'package:sirtl3b_app/features/player/player_gate.dart';
import 'package:sirtl3b_app/features/venue/venue_widgets.dart';
import 'package:sirtl3b_app/main.dart';
import 'package:sirtl3b_app/state/app_store.dart';
import 'package:sirtl3b_app/widgets/ui.dart';

void main() {
  testWidgets('SIR TL3B renders Splash with brand logo and transitions to Onboarding',
      (WidgetTester tester) async {
    Env.loadForTest();
    await tester.pumpWidget(const PlaygroundRoot());
    await tester.pump();
    expect(find.text('SIR TL3B'), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('Find pitches'), findsOneWidget);
  });

  testWidgets('QR + PIN verification enforces rotation, tenant isolation, lockout, and single-use check-in',
      (WidgetTester tester) async {
    Env.loadForTest();
    final store = AppStore();

    // Confirmed booking b19 belongs to Atlas Football (tenant t1)
    final initialPass = store.passForBooking('b19');
    expect(initialPass, isNotNull);

    // Cross-tenant QR (b1 belongs to City Soccer Arena, tenant t2) is rejected in t1
    final otherPass = store.passForBooking('b1')!;
    final crossOutcome = store.verifyBookingQrPin(
      qrToken: otherPass.qrToken,
      pin: otherPass.pin,
      actor: Role.staff,
    );
    expect(crossOutcome.isVerified, isFalse);
    expect(crossOutcome.message, contains('FORBIDDEN'));

    // Rotating b19 invalidates old QR token and issues a fresh one
    final rotatedPass = store.rotateBookingPass('b19', actor: Role.player);
    expect(rotatedPass, isNotNull);
    expect(rotatedPass!.qrToken, isNot(equals(initialPass!.qrToken)));

    final staleAttempt = store.verifyBookingQrPin(
      qrToken: initialPass.qrToken,
      pin: initialPass.pin,
      actor: Role.staff,
    );
    expect(staleAttempt.isVerified, isFalse);

    // Wrong PIN decrements attemptsLeft
    final wrongPin = rotatedPass.pin == '0000' ? '1111' : '0000';
    final wrongOutcome = store.verifyBookingQrPin(
      qrToken: rotatedPass.qrToken,
      pin: wrongPin,
      actor: Role.staff,
    );
    expect(wrongOutcome.isVerified, isFalse);
    expect(wrongOutcome.attemptsLeft, equals(4));

    // Valid QR + PIN checks player in atomically
    final okOutcome = store.verifyBookingQrPin(
      qrToken: rotatedPass.qrToken,
      pin: rotatedPass.pin,
      actor: Role.staff,
    );
    expect(okOutcome.isVerified, isTrue);
    expect(okOutcome.booking?.status, equals(BookingStatus.checkedIn));
    expect(okOutcome.booking?.verificationMethod, equals(VerificationMethod.qrPin));

    // Reusing the same QR + PIN fails as alreadyUsed
    final reuseOutcome = store.verifyBookingQrPin(
      qrToken: rotatedPass.qrToken,
      pin: rotatedPass.pin,
      actor: Role.staff,
    );
    expect(reuseOutcome.isVerified, isFalse);
    expect(reuseOutcome.result, equals(VerificationAttemptResult.alreadyUsed));

    // 5 wrong PIN attempts on b5 lock the pass
    final b5Pass = store.passForBooking('b5')!;
    final b5Wrong = b5Pass.pin == '0000' ? '1111' : '0000';
    QrPinVerifyOutcome? lastFail;
    for (var i = 0; i < 5; i++) {
      lastFail = store.verifyBookingQrPin(
        qrToken: b5Pass.qrToken,
        pin: b5Wrong,
        actor: Role.staff,
      );
    }
    expect(lastFail?.result, equals(VerificationAttemptResult.locked));
    final lockedWithRightPin = store.verifyBookingQrPin(
      qrToken: b5Pass.qrToken,
      pin: b5Pass.pin,
      actor: Role.staff,
    );
    expect(lockedWithRightPin.isVerified, isFalse);
    expect(lockedWithRightPin.result, equals(VerificationAttemptResult.locked));

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('Attendance no-show dispute excludes booking while open and updates reliability on acceptance',
      (WidgetTester tester) async {
    Env.loadForTest();
    final store = AppStore();

    final before = store.reliabilityForPlayer();
    expect(before.completedGames, equals(5));
    expect(before.eligibleNoShows, equals(1));
    expect(before.hasMinimumSample, isTrue);

    // Open dispute on b20 -> immediately excluded from eligibleNoShows
    final disp = store.openAttendanceDispute(
      bookingId: 'b20',
      reason: 'Arrived 10 minutes early; scanner at front desk was offline.',
    );
    expect(disp, isNotNull);
    expect(disp!.status, equals(DisputeStatus.open));

    final whileOpen = store.reliabilityForPlayer();
    expect(whileOpen.eligibleNoShows, equals(0));
    expect(whileOpen.openDisputedNoShows, equals(1));
    expect(whileOpen.attendanceRate, equals(100.0));

    // Owner accepts dispute -> moves to excusedNoShows
    store.resolveAttendanceDispute(
      disputeId: disp.id,
      decision: DisputeStatus.accepted,
      note: 'Confirmed with evening receptionist.',
      actor: Role.owner,
    );

    final afterAccept = store.reliabilityForPlayer();
    expect(afterAccept.openDisputedNoShows, equals(0));
    expect(afterAccept.excusedNoShows, equals(1));
    expect(afterAccept.attendanceRate, equals(100.0));

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('Login and Sign up match Clerk fields without prefilled playground24 or City field',
      (WidgetTester tester) async {
    Env.loadForTest();
    final store = AppStore(useMockData: false);
    final auth = ClerkAuthService(backend: MockClerkAuthBackend());
    await auth.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppStore>.value(value: store),
          ChangeNotifierProvider<ClerkAuthService>.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: PlayerGate()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Dismiss onboarding
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Login screen: no prefilled demo password
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('playground24'), findsNothing);
    expect(find.text('Email or username'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    // Switch to Sign up (`RichText` link)
    final createLink = find.textContaining('Create account', findRichText: true);
    await tester.ensureVisible(createLink);
    await tester.tap(createLink);
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
    expect(
      find.text('Welcome! Please fill in the details to get started.'),
      findsOneWidget,
    );
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Full name'), findsNothing);
    expect(find.text('City'), findsNothing);
    expect(find.text('playground24'), findsNothing);
  });

  testWidgets(
      'New player fills profile information after account creation and transitions to Home',
      (WidgetTester tester) async {
    Env.loadForTest();
    final store = AppStore(useMockData: false);
    store.setProfile(
      const PlayerProfile(
        id: 'prof_new_1',
        clerkUserId: 'user_new_1',
        name: 'Player',
        email: 'amine.new@sirtl3b.ma',
        emailVerified: true,
        city: '',
        position: 'Midfielder',
      ),
    );
    store.setFlag(playerAuthed: true, playerProfileCompleted: false);

    final auth = ClerkAuthService(backend: MockClerkAuthBackend());
    await auth.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppStore>.value(value: store),
          ChangeNotifierProvider<ClerkAuthService>.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: PlayerApp()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Player lands on the post-signup profile setup screen
    expect(find.text('Complete your player profile'), findsOneWidget);
    expect(find.text('Save & go to Home'), findsOneWidget);

    // 2. Submitting without required Full name & City shows inline validation
    await tester.tap(find.text('Save & go to Home'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter your full name (at least 2 characters).'),
      findsOneWidget,
    );
    expect(
      find.text('Select your city to discover nearby pitches.'),
      findsOneWidget,
    );
    expect(store.flags.playerProfileCompleted, isFalse);

    // 3. Fill Full name, select City (Tangier), format (5v5), and position (Forward)
    await tester.enterText(find.byType(TextField).first, 'Amine Rahimi');
    await tester.ensureVisible(find.text('Tangier'));
    await tester.tap(find.text('Tangier'));
    await tester.ensureVisible(find.text('5v5'));
    await tester.tap(find.text('5v5'));
    await tester.ensureVisible(find.text('Forward'));
    await tester.tap(find.text('Forward'));
    await tester.pumpAndSettle();

    // 4. Save & go to Home -> updates profile and enters the Home app
    await tester.tap(find.text('Save & go to Home'));
    await tester.pumpAndSettle();

    expect(store.flags.playerProfileCompleted, isTrue);
    expect(store.profile.name, equals('Amine Rahimi'));
    expect(store.profile.city, equals('Tangier'));
    expect(store.profile.preferredFormat, equals('5v5'));
    expect(store.profile.position, equals('Forward'));
    expect(find.text('Complete your player profile'), findsNothing);
    expect(find.text('Home'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
      'Tenant & Staff Spaces sheet allows creating a tenant space and joining staff space',
      (WidgetTester tester) async {
    Env.loadForTest();
    final store = AppStore(useMockData: true);
    store.setPlan(PlanId.pro, BillingCycle.monthly);
    store.setProfile(store.profile.copyWith(emailVerified: true));
    final createdInv = await store.inviteStaffMember(
      email: store.profile.email,
      role: StaffRole.receptionist,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showWorkspaceSwitcherSheet(context),
                  child: const Text('Open Spaces'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open Spaces sheet
    await tester.tap(find.text('Open Spaces'));
    await tester.pumpAndSettle();

    expect(find.text('Spaces & Workspaces'), findsOneWidget);
    expect(find.text('Player Space'), findsOneWidget);
    expect(find.text('Create Tenant Space'), findsOneWidget);
    expect(find.text('Join Staff Space'), findsOneWidget);

    // Create Tenant Space flow (allowed on Pro plan: up to 3 workspaces)
    await tester.ensureVisible(find.text('Create Tenant Space'));
    await tester.tap(find.text('Create Tenant Space'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Atlas Arena Agadir');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PgButton, 'Create Tenant Space'));
    await tester.pumpAndSettle();

    expect(store.role, equals(Role.owner));
    expect(store.business.name, equals('Atlas Arena Agadir'));

    // Join Staff Space flow (Review Invitation -> Explicit Accept)
    await tester.tap(find.text('Open Spaces'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Join Staff Space'));
    await tester.tap(find.text('Join Staff Space'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, createdInv.inviteUrl!);
    await tester.tap(find.widgetWithText(PgButton, 'Review Invitation'));
    await tester.pumpAndSettle();

    expect(find.text('Accept & Join Staff Space'), findsOneWidget);
    await tester.tap(find.widgetWithText(PgButton, 'Accept & Join Staff Space'));
    await tester.pumpAndSettle();

    expect(store.role, equals(Role.staff));
    expect(store.flags.staffAuthed, isTrue);

    // Language switching (en / fr / ar + RTL)
    await store.setLocale('fr');
    expect(store.localeCode, equals('fr'));
    expect(store.isRtl, isFalse);
    expect(store.settings.language, equals('Français'));

    await store.setLocale('ar');
    expect(store.localeCode, equals('ar'));
    expect(store.isRtl, isTrue);
    expect(store.settings.language, equals('العربية'));

    await store.setLocale('en');
    expect(store.localeCode, equals('en'));
    expect(store.isRtl, isFalse);
    expect(store.settings.language, equals('English'));

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
      'Profile Language picker, Settings Language picker, and Profile Sign out work end-to-end',
      (WidgetTester tester) async {
    Env.loadForTest();
    final clerkAuth = ClerkAuthService(backend: MockClerkAuthBackend());
    await clerkAuth.initialize();
    await clerkAuth.signInWithGoogle(
      mockEmail: 'player@sirtl3b.ma',
      mockDisplayName: 'Mostafa',
    );
    final store = AppStore(useMockData: true);
    store.setFlag(playerAuthed: true, playerProfileCompleted: true);

    await tester.pumpWidget(
      PlaygroundRoot(store: store, clerkAuth: clerkAuth),
    );
    await tester.pumpAndSettle();

    // Navigate to Profile tab
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    // 1. Tap Language directly in Profile -> select Français
    await tester.ensureVisible(find.text('Language'));
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    expect(find.text('Français'), findsOneWidget);
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(store.localeCode, equals('fr'));
    expect(find.text('Se déconnecter'), findsOneWidget);

    // 2. Open Settings -> tap Langue -> select العربية
    await tester.ensureVisible(find.text('Paramètres'));
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Langue'));
    await tester.tap(find.text('Langue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(store.localeCode, equals('ar'));
    expect(store.isRtl, isTrue);

    // Go back to Profile
    final backBtn = find.bySemanticsLabel('Back');
    await tester.ensureVisible(backBtn);
    await tester.tap(backBtn);
    await tester.pumpAndSettle();

    // 3. Tap Sign out in Profile -> dialog opens -> confirm -> signed out
    final signOutText = find.text('تسجيل الخروج');
    await tester.ensureVisible(signOutText);
    await tester.tap(signOutText);
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الخروج?'), findsOneWidget);

    await tester.tap(find.widgetWithText(PgButton, 'تسجيل الخروج'));
    await tester.pumpAndSettle();

    expect(clerkAuth.isSignedIn, isFalse);
    expect(store.flags.playerAuthed, isFalse);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
      'Real QrImageView renders, QR-only & PIN-only check-in both succeed, and Bookings shows all status filters',
      (WidgetTester tester) async {
    Env.loadForTest();
    final store = AppStore(useMockData: true);

    // 1. QR-only check-in succeeds without requiring a PIN
    final b19Pass = store.passForBooking('b19')!;
    final qrOnly = store.verifyBookingQrPin(
      qrToken: b19Pass.qrToken,
      pin: '',
      actor: Role.owner,
    );
    expect(qrOnly.isVerified, isTrue);
    expect(qrOnly.booking?.status, equals(BookingStatus.checkedIn));

    // 2. PIN-only check-in succeeds without requiring a QR token
    final b5Pass = store.passForBooking('b5')!;
    final pinOnly = store.verifyBookingQrPin(
      qrToken: '',
      pin: b5Pass.pin,
      bookingId: 'b5',
      actor: Role.owner,
    );
    expect(pinOnly.isVerified, isTrue);
    expect(pinOnly.booking?.status, equals(BookingStatus.checkedIn));

    // 3. Real scannable QrImageView renders inside OpaqueQrCodeView
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: OpaqueQrCodeView(token: 'pgqr_test_real_qr_token_123456'),
          ),
        ),
      ),
    );
    expect(find.byType(QrImageView), findsOneWidget);

    // 4. Player Bookings tab shows All + every reservation status filter chip
    final clerkAuth = ClerkAuthService(backend: MockClerkAuthBackend());
    await clerkAuth.initialize();
    await clerkAuth.signInWithGoogle(
      mockEmail: 'player@sirtl3b.ma',
      mockDisplayName: 'Mostafa',
    );
    store.setFlag(playerAuthed: true, playerProfileCompleted: true);
    await tester.pumpWidget(
      PlaygroundRoot(store: store, clerkAuth: clerkAuth),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(PgChip, 'All'), findsOneWidget);
    expect(find.widgetWithText(PgChip, 'Pending'), findsOneWidget);
    expect(find.widgetWithText(PgChip, 'Confirmed'), findsOneWidget);
    expect(find.widgetWithText(PgChip, 'Checked in'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
      'Production mode hides static seed customers and never fabricates unsynced local QR passes',
      (WidgetTester tester) async {
    Env.loadForTest();
    final liveStore = AppStore(useMockData: false);

    // 1. Live mode starts with zero static demo data
    expect(liveStore.bookings, isEmpty);
    expect(liveStore.pitches, isEmpty);
    expect(liveStore.passForBooking('b19'), isNull);

    // 2. CustomersScreen in production mode never shows static Yassine Kettani / Salma Ait Lahcen
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: liveStore,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: CustomersScreen(onOpenBooking: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yassine Kettani'), findsNothing);
    expect(find.text('Salma Ait Lahcen'), findsNothing);
    expect(find.text('0 players'), findsOneWidget);
  });

  test(
      '2h booking at 15:00 marks both 15:00 and 16:00 busy, leaves 17:00 free, and sums hour-by-hour prices',
      () {
    Env.loadForTest();
    final store = AppStore(useMockData: true);
    final tomorrow = dayKey(1);
    final p = store.pitchById('p1');

    // Before booking: 15:00, 16:00, and 17:00 are available
    expect(store.slotState('p1', tomorrow, '15:00'), equals(SlotState.available));
    expect(store.slotState('p1', tomorrow, '16:00'), equals(SlotState.available));
    expect(store.slotState('p1', tomorrow, '17:00'), equals(SlotState.available));
    expect(store.canBook('p1', tomorrow, '15:00', 120), isTrue);

    // Price calculation sums both hours individually (including across peak transitions)
    final expected2h =
        hourlyPrice(p, tomorrow, '15:00') + hourlyPrice(p, tomorrow, '16:00');
    expect(bookingTotalPrice(p, tomorrow, '15:00', 120), equals(expected2h));

    // Create a 2h (120 min) booking at 15:00
    store.createBooking(
      pitchId: 'p1',
      date: tomorrow,
      time: '15:00',
      duration: 120,
      price: expected2h,
      name: 'Mostafa',
    );

    // Both 15:00 AND 16:00 are now busy; 17:00 is the next available hour!
    expect(store.slotState('p1', tomorrow, '15:00'), isNot(SlotState.available));
    expect(store.slotState('p1', tomorrow, '16:00'), isNot(SlotState.available));
    expect(store.slotState('p1', tomorrow, '17:00'), equals(SlotState.available));
    // Booking 2h starting at 14:00 is blocked because 15:00 is busy
    expect(store.canBook('p1', tomorrow, '14:00', 120), isFalse);
    // Booking 1h at 14:00 or 2h at 17:00 still works
    expect(store.canBook('p1', tomorrow, '14:00', 60), isTrue);
    expect(store.canBook('p1', tomorrow, '17:00', 120), isTrue);
  });
}
