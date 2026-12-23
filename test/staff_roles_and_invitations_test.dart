import 'package:flutter_test/flutter_test.dart';
import 'package:sirtl3b_app/core/env/env.dart';
import 'package:sirtl3b_app/data/models.dart';
import 'package:sirtl3b_app/data/seed.dart';
import 'package:sirtl3b_app/state/app_store.dart';
import 'package:sirtl3b_app/widgets/ui.dart';

void main() {
  setUp(() {
    Env.loadForTest();
  });

  group('Subscription-Based Tenant Workspace Limits', () {
    test('Starter allows 1 workspace, Pro allows 3, Business allows 10', () {
      expect(planById(PlanId.starter).maxTenants, equals(1));
      expect(planById(PlanId.pro).maxTenants, equals(3));
      expect(planById(PlanId.business).maxTenants, equals(10));
    });

    test('Owner on Starter plan cannot create more than 1 workspace', () async {
      final store = AppStore(useMockData: true);
      // Mock store starts with 2 owner workspaces (t1, t2) on Starter plan -> at limit
      expect(store.canCreateAnotherTenant, isFalse);
      expect(
        () => store.createTenantWorkspace(
          name: 'Extra Venue',
          slug: 'extra-venue',
        ),
        throwsException,
      );

      // Upgrading to Pro (max 3) unlocks creating a 3rd workspace
      store.setPlan(PlanId.pro, BillingCycle.monthly);
      expect(store.canCreateAnotherTenant, isTrue);
      await store.createTenantWorkspace(
        name: 'Atlas Pro Venue',
        slug: 'atlas-pro-venue',
      );
      expect(store.role, equals(Role.owner));
      expect(store.business.name, equals('Atlas Pro Venue'));
    });
  });

  group('Staff Role Hierarchy & Default Permissions', () {
    test('Owner is NOT a selectable StaffRole; only Manager, Receptionist, Groundskeeper', () {
      expect(
        StaffRole.values,
        equals([
          StaffRole.manager,
          StaffRole.receptionist,
          StaffRole.groundskeeper,
        ]),
      );
    });

    test('Manager, Receptionist, and Groundskeeper defaults match policy', () {
      final mgr = defaultPermissionsForStaffRole(StaffRole.manager);
      expect(mgr[PermKey.bookings], isTrue);
      expect(mgr[PermKey.requests], isTrue);
      expect(mgr[PermKey.walkins], isTrue);
      expect(mgr[PermKey.checkin], isTrue);
      expect(mgr[PermKey.revenue], isTrue);
      expect(mgr[PermKey.settings], isFalse);

      final rec = defaultPermissionsForStaffRole(StaffRole.receptionist);
      expect(rec[PermKey.bookings], isTrue);
      expect(rec[PermKey.requests], isTrue);
      expect(rec[PermKey.walkins], isTrue);
      expect(rec[PermKey.checkin], isTrue);
      expect(rec[PermKey.revenue], isFalse);
      expect(rec[PermKey.settings], isFalse);

      final gk = defaultPermissionsForStaffRole(StaffRole.groundskeeper);
      expect(gk[PermKey.bookings], isTrue);
      expect(gk[PermKey.requests], isFalse);
      expect(gk[PermKey.walkins], isFalse);
      expect(gk[PermKey.checkin], isFalse);
      expect(gk[PermKey.revenue], isFalse);
      expect(gk[PermKey.settings], isFalse);
    });

    test('Customized staff permissions track overrides and reset cleanly to defaults', () async {
      final store = AppStore(useMockData: true);
      final target = store.staff.firstWhere((m) => !m.isOwner);
      final customPerms = Map<PermKey, bool>.from(
        defaultPermissionsForStaffRole(StaffRole.receptionist),
      )..[PermKey.revenue] = true;

      await store.updateStaffMemberPermissions(
        target.copyWith(
          role: StaffRole.receptionist,
          permissions: customPerms,
        ),
      );

      final saved = store.staff.firstWhere((m) => m.id == target.id);
      expect(saved.role, equals(StaffRole.receptionist));
      expect(saved.permissions[PermKey.revenue], isTrue);
      expect(saved.customOverrides[PermKey.revenue], isTrue);

      await store.updateStaffMemberPermissions(saved, resetToDefaults: true);
      final reset = store.staff.firstWhere((m) => m.id == target.id);
      expect(reset.permissions[PermKey.revenue], isFalse);
      expect(reset.customOverrides, isEmpty);
    });
  });

  group('Universal Staff Invitations, Seat Limits & Email Verification', () {
    test('Extracts raw token from sirt3lb.app/invite/TOKEN, localhost, app.sirt3lb.app, custom scheme, and raw code', () {
      expect(
        extractInvitationToken('https://sirt3lb.app/invite/xyz789'),
        equals('xyz789'),
      );
      expect(
        extractInvitationToken('http://localhost:55721/invite/abc123'),
        equals('abc123'),
      );
      expect(
        extractInvitationToken('http://localhost:55721/invite?token=abc123'),
        equals('abc123'),
      );
      expect(
        extractInvitationToken('io.sirtl3b.app://invite/mob456'),
        equals('mob456'),
      );
      expect(
        extractInvitationToken('https://app.sirt3lb.app/?invite=web999'),
        equals('web999'),
      );
      expect(
        extractInvitationToken('  raw-token-001  '),
        equals('raw-token-001'),
      );
    });

    test('Inviting staff enforces seat limits, previews role/email match, and revokes cleanly', () async {
      final store = AppStore(useMockData: true);
      store.setPlan(PlanId.pro, BillingCycle.monthly); // 10 staff seats

      final inv = await store.inviteStaffMember(
        email: 'new.reception@sirtl3b.ma',
        role: StaffRole.receptionist,
        baseUrl: 'http://localhost:55721',
      );
      expect(inv.inviteUrl, startsWith('http://localhost:55721/invite/'));
      expect(inv.rawToken, isNotNull);

      // Wrong email user previews invitation -> emailMatchesCurrentUser is false
      store.setProfile(store.profile.copyWith(
        email: 'other.person@sirtl3b.ma',
        emailVerified: true,
      ));
      final mismatch = await store.previewStaffInvitation(inv.rawToken!);
      expect(mismatch.isValid, isTrue);
      expect(mismatch.role, equals(StaffRole.receptionist));
      expect(mismatch.emailMatchesCurrentUser, isFalse);

      // Matching verified email -> emailMatchesCurrentUser is true
      store.setProfile(store.profile.copyWith(
        email: 'new.reception@sirtl3b.ma',
        emailVerified: true,
      ));
      final matched = await store.previewStaffInvitation(inv.rawToken!);
      expect(matched.isValid, isTrue);
      expect(matched.emailMatchesCurrentUser, isTrue);

      // Revoking invalidates the invitation
      await store.revokeStaffInvitation(inv.id);
      final revoked = await store.previewStaffInvitation(inv.rawToken!);
      expect(revoked.isValid, isFalse);
    });

    test('Seat limit blocks inviting when active staff + pending invitations reaches plan cap', () async {
      final store = AppStore(useMockData: true);
      store.setPlan(PlanId.starter, BillingCycle.monthly); // 2 staff seats
      // Seed mock store already has >= 2 active staff members on Starter
      expect(store.usedStaffSeats >= planById(PlanId.starter).staff, isTrue);
      expect(
        () => store.inviteStaffMember(
          email: 'blocked@sirtl3b.ma',
          role: StaffRole.groundskeeper,
        ),
        throwsException,
      );
    });
  });
}
