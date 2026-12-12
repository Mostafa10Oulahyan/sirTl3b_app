import 'package:flutter_test/flutter_test.dart';
import 'package:sirtl3b_app/core/env/env.dart';
import 'package:sirtl3b_app/data/models.dart';
import 'package:sirtl3b_app/main.dart';
import 'package:sirtl3b_app/state/app_store.dart';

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
}
