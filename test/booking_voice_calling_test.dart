import 'package:flutter_test/flutter_test.dart';
import 'package:sirtl3b_app/core/env/env.dart';
import 'package:sirtl3b_app/data/models.dart';
import 'package:sirtl3b_app/state/app_store.dart';

Booking _makeBooking({
  required String id,
  required BookingStatus status,
  BookingSource source = BookingSource.app,
}) {
  return Booking(
    id: id,
    code: 'PG-$id',
    pitchId: 'p1',
    date: '2026-12-22',
    time: '20:00',
    duration: 60,
    price: 250,
    status: status,
    source: source,
    customer: const BookingCustomer(
      id: 'player-1',
      name: 'Youssef Benali',
      email: 'youssef@sirt3lb.app',
    ),
    createdAt: 1700000000000,
    paymentCollected: false,
    timeline: const [],
  );
}

void main() {
  setUp(() {
    Env.loadForTest();
  });

  group('Booking-Status Voice Call Rules', () {
    test('Pending booking: Owner can call Player, Player CANNOT call Owner', () async {
      final store = AppStore(useMockData: true);
      final pending = _makeBooking(id: 'bk1', status: BookingStatus.pending);

      expect(store.canActorCallBooking(pending, Role.owner), isTrue);
      expect(store.canActorCallBooking(pending, Role.player), isFalse);

      // Player attempting to call on a pending booking must be rejected
      expect(
        () => store.startBookingCall(booking: pending, actor: Role.player),
        throwsException,
      );

      // Owner can initiate call on pending booking
      final call = await store.startBookingCall(
        booking: pending,
        actor: Role.owner,
      );
      expect(call.bookingId, equals('bk1'));
      expect(call.callerRole, equals('owner'));
      expect(call.status, equals(BookingCallStatus.ringing));

      await store.endActiveCall();
      expect(store.activeCall, isNull);
    });

    test('Accepted booking: both Player and Owner can call', () async {
      final store = AppStore(useMockData: true);
      final accepted = _makeBooking(id: 'bk2', status: BookingStatus.confirmed);

      expect(store.canActorCallBooking(accepted, Role.player), isTrue);
      expect(store.canActorCallBooking(accepted, Role.owner), isTrue);

      final call = await store.startBookingCall(
        booking: accepted,
        actor: Role.player,
      );
      expect(call.callerRole, equals('player'));
      store.toggleCallMute();
      expect(store.activeCall?.muted, isTrue);

      await store.acceptIncomingCall();
      expect(store.activeCall?.status, equals(BookingCallStatus.accepted));

      await store.endActiveCall();
      expect(store.activeCall, isNull);
    });

    test('Refused, cancelled, completed, and no-show bookings block all calls and terminate active calls', () async {
      final store = AppStore(useMockData: true);
      for (final st in const [
        BookingStatus.rejected,
        BookingStatus.cancelled,
        BookingStatus.completed,
        BookingStatus.noShow,
      ]) {
        final b = _makeBooking(id: 'bk_${st.name}', status: st);
        expect(store.canActorCallBooking(b, Role.player), isFalse);
        expect(store.canActorCallBooking(b, Role.owner), isFalse);
        expect(store.canActorCallBooking(b, Role.staff), isFalse);
      }

      // Active call is terminated immediately when booking is cancelled
      final accepted = _makeBooking(id: 'bk_cancel', status: BookingStatus.confirmed);
      await store.startBookingCall(booking: accepted, actor: Role.owner);
      expect(store.activeCall, isNotNull);

      store.terminateCallsForBooking('bk_cancel');
      expect(store.activeCall, isNull);
    });
  });

  group('Owner Call Delegation & WebRTC ICE Config', () {
    test('Defaults to owner_only; Owner can delegate to active staff and revoke immediately', () async {
      final store = AppStore(useMockData: true);
      expect(store.tenantCallSettings.mode, equals(CallDelegationMode.ownerOnly));
      expect(store.tenantCallSettings.authorizedMemberIds, isEmpty);

      final activeStaff = store.staff
          .where((m) => !m.isOwner && m.status == StaffStatus.active)
          .first;

      await store.saveTenantCallSettings(
        mode: CallDelegationMode.ownerAndStaff,
        authorizedMemberIds: [activeStaff.id],
      );
      expect(store.tenantCallSettings.mode, equals(CallDelegationMode.ownerAndStaff));
      expect(store.tenantCallSettings.isMemberAuthorized(activeStaff.id), isTrue);

      // Revoking returns to owner_only and clears authorized recipients
      await store.saveTenantCallSettings(
        mode: CallDelegationMode.ownerOnly,
        authorizedMemberIds: const [],
      );
      expect(store.tenantCallSettings.isMemberAuthorized(activeStaff.id), isFalse);
    });

    test('Uses free Google STUN by default and includes TURN when configured', () {
      Env.loadForTest();
      final devIce = Env.webrtcIceServers;
      expect(devIce.length, equals(1));
      expect(devIce.first['urls'], contains('stun:stun.l.google.com:19302'));

      Env.loadForTest({
        'WEBRTC_TURN_URL': 'turn:turn.sirt3lb.app:3478',
        'WEBRTC_TURN_USERNAME': 'sirt3lb',
        'WEBRTC_TURN_CREDENTIAL': 'test-cred',
      });
      final prodIce = Env.webrtcIceServers;
      expect(prodIce.length, equals(2));
      expect(prodIce.last['urls'], equals('turn:turn.sirt3lb.app:3478'));
      expect(prodIce.last['username'], equals('sirt3lb'));
    });
  });
}
