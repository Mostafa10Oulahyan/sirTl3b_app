import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/i18n/app_l10n.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';
import '../player/player_booking_flow.dart';
import '../player/player_profile.dart';
import '../venue/venue_widgets.dart';
import 'owner_dashboard.dart';
import 'owner_onboarding.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({super.key, required this.nav});
  final NavStack nav;

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final pl = planById(s.plan.id);
    final uniquePlayers =
        v.venueBookings.map((b) => b.customer.name).toSet().length;
    const reviewsToReply = 2;

    return Screen(
      children: [
        OwnerHeader(nav: nav),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: GestureDetector(
            onTap: () => nav.push('subscription'),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.forest, Color(0xFF132219)],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.lime.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      LucideIcons.crown,
                      size: 20,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current plan',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.fg.withValues(alpha: 0.7),
                          ),
                        ),
                        Text(
                          '${pl.name} · ${pl.monthly} DH/mo',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: AppColors.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'Manage',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.lime,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.userPlus,
                  label: 'Walk-in',
                  onTap: () => nav.push('walkin'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.users,
                  label: 'Customers',
                  onTap: () => nav.push('customers'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.shieldCheck,
                  label: 'Staff',
                  onTap: () => nav.push('staff'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAction(
                  icon: LucideIcons.trendingUp,
                  label: 'Analytics',
                  onTap: () => nav.push('analytics'),
                ),
              ),
            ],
          ),
        ),
        Section(
          title: AppL10n.of(context)('owner.business'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: PgCard(
              clip: true,
              child: Column(
                children: [
                  ListRow(
                    icon: LucideIcons.percent,
                    title: AppL10n.of(context)('owner.pricing'),
                    subtitle: 'Weekday, weekend, peak & discounts',
                    onTap: () => nav.push('pricing'),
                  ),
                  ListRow(
                    icon: LucideIcons.clock,
                    title: AppL10n.of(context)('owner.opening_hours'),
                    subtitle: 'Weekly hours, closed days, blocked slots',
                    onTap: () => nav.push('availability'),
                  ),
                  ListRow(
                    icon: LucideIcons.star,
                    title: AppL10n.of(context)('owner.reviews'),
                    subtitle: '$reviewsToReply awaiting reply',
                    onTap: () => nav.push('reviews'),
                  ),
                  ListRow(
                    icon: LucideIcons.users,
                    title: AppL10n.of(context)('owner.customers'),
                    subtitle: '$uniquePlayers players',
                    onTap: () => nav.push('customers'),
                  ),
                  ListRow(
                    icon: LucideIcons.shieldCheck,
                    title: AppL10n.of(context)('owner.staff_roles'),
                    onTap: () => nav.push('staff'),
                  ),
                  ListRow(
                    icon: LucideIcons.phoneCall,
                    title: AppL10n.of(context)('owner.call_settings'),
                    subtitle: s.tenantCallSettings.mode ==
                            CallDelegationMode.ownerAndStaff
                        ? 'Owner + ${s.tenantCallSettings.authorizedMemberIds.length} authorized staff'
                        : 'Owner only (default)',
                    onTap: () => nav.push('callSettings'),
                  ),
                  ListRow(
                    icon: LucideIcons.chartColumn,
                    title: AppL10n.of(context)('owner.analytics'),
                    onTap: () => nav.push('analytics'),
                  ),
                  ListRow(
                    icon: LucideIcons.creditCard,
                    title: AppL10n.of(context)('owner.subscription'),
                    isLast: true,
                    onTap: () => nav.push('subscription'),
                  ),
                ],
              ),
            ),
          ),
        ),
        Section(
          title: AppL10n.of(context)('owner.account'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: PgCard(
              clip: true,
              child: Column(
                children: [
                  ListRow(
                    icon: LucideIcons.bell,
                    title: AppL10n.of(context)('profile.notifications'),
                    onTap: () => nav.push('notifications'),
                  ),
                  ListRow(
                    icon: LucideIcons.settings,
                    title: AppL10n.of(context)('owner.business_settings'),
                    subtitle: s.business.address,
                    onTap: () => nav.push('settings'),
                  ),
                  ListRow(
                    icon: LucideIcons.building2,
                    title: AppL10n.of(context)('owner.switch_workspace'),
                    subtitle: '${s.activeTenant.name} · ${s.activeTenant.city}',
                    onTap: () => showWorkspaceSwitcherSheet(context),
                  ),
                  ListRow(
                    icon: LucideIcons.smartphone,
                    title: AppL10n.of(context)('owner.open_staff'),
                    subtitle: 'See what your team sees',
                    onTap: () => s.go(Role.staff, 'today'),
                  ),
                  ListRow(
                    icon: LucideIcons.house,
                    title: AppL10n.of(context)('owner.switch_player'),
                    subtitle: 'Book a pitch as a player',
                    isLast: true,
                    onTap: () => s.go(Role.player, 'home'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class StaffManagementScreen extends StatelessWidget {
  const StaffManagementScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final seats = planById(s.plan.id).staff;
    final usedSeats = s.usedStaffSeats;
    final atLimit = seats < 90 && usedSeats >= seats;
    final owners = s.staff.where((m) => m.isOwner).toList();
    final staffMembers = s.staff.where((m) => !m.isOwner).toList();
    final pendingInvites = s.pendingInvitations;

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(
          title: const Text('Staff & roles'),
          subtitle:
              '$usedSeats of ${seats > 90 ? 'unlimited' : seats} staff seats used',
          onBack: nav.pop,
          right: PgButton(
            size: PgButtonSize.sm,
            icon: LucideIcons.userPlus,
            onPressed: atLimit
                ? () {
                    s.toast(
                      'Staff seat limit reached ($usedSeats/$seats). Upgrade plan to add more.',
                      ToastTone.error,
                    );
                    nav.push('subscription');
                  }
                : () => _openInvite(context, s),
            child: const Text('Invite'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PgProgress(
                value: seats > 90
                    ? 0
                    : ((usedSeats / max(1, seats)) * 100).clamp(0, 100),
              ),
              if (atLimit) ...[
                const SizedBox(height: 10),
                PgCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.triangleAlert,
                        size: 16,
                        color: AppColors.warn,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'All staff seats on your plan are used. Upgrade to invite more team members.',
                          style: TextStyle(fontSize: 12, color: AppColors.fg),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PgButton(
                        size: PgButtonSize.sm,
                        variant: PgButtonVariant.secondary,
                        onPressed: () => nav.push('subscription'),
                        child: const Text('Upgrade'),
                      ),
                    ],
                  ),
                ),
              ],
              if (owners.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'WORKSPACE OWNER',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                for (final owner in owners) ...[
                  PgCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Avatar(
                          name: owner.name,
                          size: 42,
                          tone: AvatarTone.lime,
                          imageUrl: owner.avatarUrl,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                owner.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                              Text(
                                owner.email.isNotEmpty
                                    ? 'Owner · ${owner.email}'
                                    : 'Owner · Full tenant & billing access',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Tag(
                          tone: TagTone.lime,
                          child: Text('Owner'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
              const SizedBox(height: 14),
              const Text(
                'STAFF MEMBERS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              if (staffMembers.isEmpty)
                const PgCard(
                  padding: EdgeInsets.all(16),
                  child: EmptyState(
                    icon: LucideIcons.users,
                    title: 'No staff members yet',
                    body:
                        'Invite a Manager, Receptionist, or Groundskeeper by email. They create their own secure Clerk account.',
                  ),
                )
              else
                for (final m in staffMembers) ...[
                  PgCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _openEdit(context, s, m),
                                child: Row(
                                  children: [
                                    Avatar(
                                      name: m.name,
                                      size: 42,
                                      imageUrl: m.avatarUrl,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            m.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                          Text(
                                            m.email.isNotEmpty
                                                ? '${m.role.label} · ${m.email}'
                                                : m.role.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            PgIconButton(
                              icon: LucideIcons.userMinus,
                              label: 'Remove staff',
                              onPressed: () => showPgDialog(
                                context: context,
                                title: 'Remove ${m.name}?',
                                body:
                                    'They will immediately lose access to this tenant’s Staff Space.',
                                confirmLabel: 'Remove',
                                tone: PgButtonVariant.danger,
                                onConfirm: () =>
                                    unawaited(s.revokeStaffMember(m.id)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  StatusBadge(status: m.status.name),
                                  if (m.customOverrides.isNotEmpty)
                                    const Tag(
                                      tone: TagTone.lime,
                                      child: Text('Customized'),
                                    ),
                                  for (final k in PermKey.values
                                      .where((k) => m.permissions[k] == true)
                                      .take(3))
                                    Tag(
                                      child: Text(
                                        permLabels[k]!.split(' ').first,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _openEdit(context, s, m),
                              child: const Text(
                                'Permissions',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.lime,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              if (pendingInvites.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'PENDING INVITATIONS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                for (final inv in pendingInvites) ...[
                  PgCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.line),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            LucideIcons.mail,
                            size: 17,
                            color: AppColors.lime,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                inv.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                              Text(
                                '${inv.role.label} · Pending email verification',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PgButton(
                          size: PgButtonSize.sm,
                          variant: PgButtonVariant.danger,
                          onPressed: () =>
                              unawaited(s.revokeStaffInvitation(inv.id)),
                          child: const Text('Revoke'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.lock, size: 17, color: AppColors.lime),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Owner-only actions (subscription, billing, ownership transfer) can never be granted to staff. Staff create their own Clerk password.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.muted,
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
    );
  }

  void _openEdit(BuildContext context, AppStore s, StaffMember initial) {
    if (initial.isOwner) return;
    var edit = initial;
    var saving = false;
    showPgSheet(
      context: context,
      title: initial.name,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSt) {
          final defaults = defaultPermissionsForStaffRole(edit.role);
          final hasCustom = PermKey.values.any(
            (k) => (edit.permissions[k] ?? false) != (defaults[k] ?? false),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Staff Role (sets default permissions)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in StaffRole.values)
                    PgChip(
                      active: edit.role == r,
                      onTap: () => setSt(() {
                        edit = edit.copyWith(
                          role: r,
                          permissions: Map<PermKey, bool>.from(
                            defaultPermissionsForStaffRole(r),
                          ),
                          customOverrides: const {},
                        );
                      }),
                      child: Text(r.label),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Effective permissions',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.fg,
                    ),
                  ),
                  if (hasCustom)
                    GestureDetector(
                      onTap: () => setSt(() {
                        edit = edit.copyWith(
                          permissions: Map<PermKey, bool>.from(defaults),
                          customOverrides: const {},
                        );
                      }),
                      child: const Text(
                        'Reset to defaults',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lime,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              for (final k in PermKey.values)
                () {
                  final currentVal = edit.permissions[k] ?? false;
                  final defaultVal = defaults[k] ?? false;
                  final isCustomized = currentVal != defaultVal;
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: k != PermKey.values.last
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
                                permLabels[k]!,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.fg,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Tag(
                                    tone: isCustomized
                                        ? TagTone.lime
                                        : TagTone.normal,
                                    child: Text(
                                      isCustomized
                                          ? 'Customized'
                                          : 'Role default',
                                    ),
                                  ),
                                  if (k == PermKey.revenue ||
                                      k == PermKey.settings) ...[
                                    const SizedBox(width: 6),
                                    const Text(
                                      'Sensitive',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.warn,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        Toggle(
                          on: currentVal,
                          onChanged: (v) => setSt(() {
                            final next =
                                Map<PermKey, bool>.from(edit.permissions)
                                  ..[k] = v;
                            edit = edit.copyWith(permissions: next);
                          }),
                        ),
                      ],
                    ),
                  );
                }(),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.shieldAlert,
                        size: 15, color: AppColors.muted),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Subscription, billing & ownership transfer are locked to Owner only.',
                        style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              PgButton(
                full: true,
                loading: saving,
                onPressed: saving
                    ? null
                    : () async {
                        setSt(() => saving = true);
                        try {
                          await s.updateStaffMemberPermissions(edit);
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                        } catch (e) {
                          s.toast(
                            e.toString().replaceFirst('Exception: ', ''),
                            ToastTone.error,
                          );
                          setSt(() => saving = false);
                        }
                      },
                child: const Text('Save permissions'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openInvite(BuildContext context, AppStore s) {
    var email = '';
    var role = StaffRole.receptionist;
    var submitting = false;
    String? error;
    showPgSheet(
      context: context,
      title: 'Invite staff by email',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSt) {
          final defaults = defaultPermissionsForStaffRole(role);
          final enabledLabels = PermKey.values
              .where((k) => defaults[k] == true)
              .map((k) => permLabels[k]!)
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Invite an existing user or new team member by email. They will sign in or create their own Clerk account and explicitly accept.',
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              Field(
                label: 'Staff email address',
                icon: LucideIcons.mail,
                keyboardType: TextInputType.emailAddress,
                placeholder: 'staff@venue.ma',
                value: email,
                onChanged: (v) => setSt(() => email = v),
              ),
              const SizedBox(height: 14),
              const Text(
                'Staff role (Owner cannot be invited as staff)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in StaffRole.values)
                    PgChip(
                      active: role == r,
                      onTap: () => setSt(() => role = r),
                      child: Text(r.label),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${role.label} default access:',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final lbl in enabledLabels)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• $lbl',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(fontSize: 12, color: AppColors.bad),
                ),
              ],
              const SizedBox(height: 16),
              PgButton(
                full: true,
                loading: submitting,
                onPressed: submitting || !email.contains('@')
                    ? null
                    : () async {
                        setSt(() {
                          submitting = true;
                          error = null;
                        });
                        try {
                          final origin = kIsWeb ? Uri.base.origin : null;
                          final created = await s.inviteStaffMember(
                            email: email,
                            role: role,
                            baseUrl: origin,
                          );
                          if (!sheetCtx.mounted) return;
                          Navigator.of(sheetCtx).pop();
                          if (context.mounted) {
                            _showInviteLinkDialog(context, s, created);
                          }
                        } catch (e) {
                          setSt(() {
                            error =
                                e.toString().replaceFirst('Exception: ', '');
                            submitting = false;
                          });
                        }
                      },
                child: const Text('Send invitation'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showInviteLinkDialog(
    BuildContext context,
    AppStore s,
    PendingTenantInvitation inv,
  ) {
    final link = inv.inviteUrl ?? '';
    final code = inv.rawToken ?? '';
    showPgSheet(
      context: context,
      title: 'Invitation created',
      builder: (sheetCtx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Share this single-use universal link or code with ${inv.email} (${inv.role.label}). Only that verified email can accept it.',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          if (link.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line),
              ),
              child: SelectableText(
                link,
                style: const TextStyle(fontSize: 12, color: AppColors.lime),
              ),
            ),
            const SizedBox(height: 10),
            PgButton(
              full: true,
              icon: LucideIcons.copy,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: link));
                s.toast('Universal invitation link copied');
              },
              child: const Text('Copy universal link'),
            ),
          ],
          if (code.isNotEmpty) ...[
            const SizedBox(height: 8),
            PgButton(
              full: true,
              variant: PgButtonVariant.secondary,
              icon: LucideIcons.keyRound,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                s.toast('Invitation code copied');
              },
              child: const Text('Copy invitation code'),
            ),
          ],
        ],
      ),
    );
  }
}

class PricingScreen extends StatefulWidget {
  const PricingScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  late String _pid;
  late int _price;
  late int _peakPrice;
  late int _weekendPrice;
  late int _peakFrom;
  final List<({String name, String value, bool on})> _specials = [
    (name: 'Ramadan nights · after 22:00', value: '−15%', on: true),
    (name: 'Students · Tuesday afternoons', value: '150 DH', on: true),
    (name: 'Early bird · before 12:00', value: '−20%', on: false),
  ];

  @override
  void initState() {
    super.initState();
    final v = useVenue(context, listen: false);
    final src = v.livePitches.firstOrNull ?? v.venuePitches.firstOrNull;
    _pid = src?.id ?? '';
    _price = src?.price ?? 200;
    _peakPrice = src?.peakPrice ?? 250;
    _weekendPrice = src?.weekendPrice ?? 260;
    _peakFrom = src?.peakFrom ?? 18;
  }

  void _switchPitch(Pitch p) {
    setState(() {
      _pid = p.id;
      _price = p.price;
      _peakPrice = p.peakPrice;
      _weekendPrice = p.weekendPrice;
      _peakFrom = p.peakFrom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    if (_pid.isEmpty) {
      return Screen(
        animate: ScreenAnimation.pushIn,
        children: [
          TopBar(title: const Text('Pricing rules'), onBack: widget.nav.pop),
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
              icon: LucideIcons.coins,
              title: 'No pitches yet',
              body: 'Add a pitch first to configure hourly, peak, and weekend pricing.',
            ),
          ),
        ],
      );
    }

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          onPressed: () {
            s.updatePitch(
              _pid,
              (cur) => cur.copyWith(
                price: _price,
                peakPrice: _peakPrice,
                weekendPrice: _weekendPrice,
                peakFrom: _peakFrom,
              ),
            );
            s.toast('Prices updated on marketplace');
          },
          child: const Text('Save pricing'),
        ),
      ),
      children: [
        TopBar(title: const Text('Pricing'), onBack: widget.nav.pop),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in v.livePitches)
                    PgChip(
                      active: p.id == _pid,
                      onTap: () => _switchPitch(p),
                      child: Text(p.name),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Base prices per hour',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              PgCard(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _rateRow(
                      'Weekday off-peak',
                      'Before peak hours',
                      _price,
                      (val) => setState(() => _price = val),
                    ),
                    _rateRow(
                      'Weekday peak',
                      'From $_peakFrom:00',
                      _peakPrice,
                      (val) => setState(() => _peakPrice = val),
                    ),
                    _rateRow(
                      'Weekend',
                      'Saturday & Sunday',
                      _weekendPrice,
                      (val) => setState(() => _weekendPrice = val),
                      isLast: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Peak hours start at',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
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
                  for (final h in const [17, 18, 19, 20])
                    PgChip(
                      active: _peakFrom == h,
                      onTap: () => setState(() => _peakFrom = h),
                      child: Text('$h:00'),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Special prices & discounts',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _openAddDiscount(context),
                    child: const Row(
                      children: [
                        Icon(
                          LucideIcons.plus,
                          size: 15,
                          color: AppColors.lime,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              PgCard(
                clip: true,
                child: Column(
                  children: [
                    for (int i = 0; i < _specials.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: i < _specials.length - 1
                            ? const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.line),
                                ),
                              )
                            : null,
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.forest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                LucideIcons.percent,
                                size: 17,
                                color: AppColors.lime,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _specials[i].name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  Text(
                                    _specials[i].value,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.lime,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Toggle(
                              on: _specials[i].on,
                              onChanged: (val) => setState(() {
                                _specials[i] = (
                                  name: _specials[i].name,
                                  value: _specials[i].value,
                                  on: val,
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PgCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PLAYER PREVIEW',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _previewBox('14:00', '$_price DH'),
                        const SizedBox(width: 8),
                        _previewBox('$_peakFrom:00', '$_peakPrice DH'),
                        const SizedBox(width: 8),
                        _previewBox('Sat', '$_weekendPrice DH'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rateRow(
    String title,
    String sub,
    int val,
    ValueChanged<int> onChanged, {
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 14, color: AppColors.fg),
                ),
                Text(
                  sub,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          StepperControl(value: val, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _previewBox(String time, String price) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              time,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            Text(
              price,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddDiscount(BuildContext context) {
    var name = '';
    var pct = 10;
    showPgSheet(
      context: context,
      title: 'New discount',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Field(
              label: 'Name',
              placeholder: 'e.g. Company league Mondays',
              value: name,
              onChanged: (v) => setSt(() => name = v),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Discount',
                  style: TextStyle(fontSize: 14, color: AppColors.fg),
                ),
                StepperControl(
                  value: pct,
                  step: 5,
                  suffix: '%',
                  onChanged: (v) => setSt(() => pct = min(80, v)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            PgButton(
              full: true,
              onPressed: name.trim().length < 3
                  ? null
                  : () {
                      setState(() {
                        _specials.add((
                          name: name.trim(),
                          value: '−$pct%',
                          on: true,
                        ));
                      });
                      Navigator.of(sheetCtx).pop();
                    },
              child: const Text('Add discount'),
            ),
          ],
        ),
      ),
    );
  }
}

class AvailabilityMgmtScreen extends StatelessWidget {
  const AvailabilityMgmtScreen({
    super.key,
    required this.nav,
    required this.goCalendar,
  });

  final NavStack nav;
  final VoidCallback goCalendar;

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final ids = v.venuePitches.map((p) => p.id).toSet();
    final mine = s.blocks.where((b) => ids.contains(b.pitchId)).toList();
    final upcomingClosures = s.closures
        .where((c) => c.date.compareTo(dayKey(0)) >= 0)
        .toList();

    int affected(String k) => v.venueBookings
        .where((b) =>
            b.date == k &&
            (b.status == BookingStatus.pending ||
                b.status == BookingStatus.confirmed))
        .length;

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(
          title: const Text('Opening hours'),
          subtitle: 'Availability & closures',
          onBack: nav.pop,
          right: PgButton(
            size: PgButtonSize.sm,
            variant: PgButtonVariant.secondary,
            icon: LucideIcons.calendarDays,
            onPressed: goCalendar,
            child: const Text('Calendar'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lime.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.lime.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.calendarDays,
                      size: 18,
                      color: AppColors.lime,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your calendar, walk-ins and player booking slots follow these hours automatically.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: AppColors.fg.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Weekly hours',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              PgCard(
                clip: true,
                child: Column(
                  children: [
                    for (int i = 0; i < s.hours.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: i < s.hours.length - 1
                            ? const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.line),
                                ),
                              )
                            : null,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 44,
                              child: Text(
                                weekdays[i],
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.fg,
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: s.hours[i].on
                                    ? () => _openEditDay(context, s, i)
                                    : null,
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        !s.hours[i].on
                                            ? 'Closed'
                                            : (s.hours[i].open == '00:00' &&
                                                    (s.hours[i].close == '00:00' ||
                                                        s.hours[i].close == '24:00'))
                                                ? '24h (00:00 – 00:00)'
                                                : '${s.hours[i].open} – ${s.hours[i].close}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: s.hours[i].on
                                              ? (s.hours[i].open == '00:00' &&
                                                      (s.hours[i].close == '00:00' ||
                                                          s.hours[i].close == '24:00')
                                                  ? AppColors.lime
                                                  : AppColors.fg)
                                              : AppColors.muted,
                                        ),
                                      ),
                                    ),
                                    if (s.hours[i].on) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        LucideIcons.pencil,
                                        size: 13,
                                        color: AppColors.muted,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            Toggle(
                              on: s.hours[i].on,
                              label: '${weekdays[i]} open',
                              onChanged: (val) {
                                s.setDayHours([i], on: val);
                                s.toast(
                                  '${weekdays[i]} ${val ? 'open' : 'closed'} · calendar updated',
                                  ToastTone.info,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Pitch hours',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'A pitch is bookable when both the venue and the pitch are open.',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              PgCard(
                clip: true,
                child: Column(
                  children: [
                    for (int i = 0; i < v.venuePitches.length; i++)
                      ListRow(
                        icon: LucideIcons.clock,
                        title: v.venuePitches[i].name,
                        subtitle:
                            '${v.venuePitches[i].open} – ${v.venuePitches[i].close}',
                        isLast: i == v.venuePitches.length - 1,
                        onTap: () => nav.push(
                          'pitchForm',
                          {'id': v.venuePitches[i].id},
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Closed days & custom holidays',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _openAddClosure(context, s, affected),
                    child: const Row(
                      children: [
                        Icon(
                          LucideIcons.plus,
                          size: 15,
                          color: AppColors.lime,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (upcomingClosures.isNotEmpty)
                PgCard(
                  clip: true,
                  child: Column(
                    children: [
                      for (int i = 0; i < upcomingClosures.length; i++)
                        () {
                          final c = upcomingClosures[i];
                          final n = affected(c.date);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: i < upcomingClosures.length - 1
                                ? const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(color: AppColors.line),
                                    ),
                                  )
                                : null,
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.warn.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    LucideIcons.calendarOff,
                                    size: 17,
                                    color: AppColors.warn,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.label,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: AppColors.fg,
                                        ),
                                      ),
                                      Text(
                                        '${DateFormat('EEEE, d MMMM').format(fromKey(c.date))}${n > 0 ? ' · $n booking${n > 1 ? 's' : ''} affected' : ''}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: n > 0
                                              ? AppColors.warn
                                              : AppColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    LucideIcons.trash2,
                                    size: 17,
                                    color: AppColors.muted,
                                  ),
                                  onPressed: () {
                                    s.removeClosure(c.id);
                                    s.toast(
                                      'Day reopened · calendar updated',
                                      ToastTone.info,
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        }(),
                    ],
                  ),
                )
              else
                const PgCard(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No upcoming closures.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppColors.muted),
                  ),
                ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Blocked slots & maintenance',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: goCalendar,
                    child: const Row(
                      children: [
                        Icon(
                          LucideIcons.ban,
                          size: 15,
                          color: AppColors.lime,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Block a slot',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (mine.isNotEmpty)
                PgCard(
                  clip: true,
                  child: Column(
                    children: [
                      for (int i = 0; i < mine.length; i++)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: i < mine.length - 1
                              ? const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: AppColors.line),
                                  ),
                                )
                              : null,
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  LucideIcons.wrench,
                                  size: 17,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${s.pitchById(mine[i].pitchId).name} · ${mine[i].time}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                    Text(
                                      '${relDay(mine[i].date)} · ${mine[i].reason}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PgButton(
                                size: PgButtonSize.sm,
                                variant: PgButtonVariant.secondary,
                                onPressed: () => s.toggleBlock(
                                  mine[i].pitchId,
                                  mine[i].date,
                                  mine[i].time,
                                ),
                                child: const Text('Reopen'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                )
              else
                const PgCard(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No blocked slots.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppColors.muted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _openEditDay(BuildContext context, AppStore s, int idx) {
    var open = s.hours[idx].open;
    var close = s.hours[idx].close;
    var applyScope = 'day'; // 'day' | 'open' | 'all7'
    final dayName = fmtDate(
      addDays(dayKey(0), (idx - weekdayIdx(dayKey(0)) + 7) % 7),
      weekdayOnly: true,
    );

    showPgSheet(
      context: context,
      title: '$dayName hours',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSt) {
          final is24h = open == '00:00' && (close == '00:00' || close == '24:00');
          final valid = is24h || toMin(close, isClose: true) > toMin(open);
          final slotCount = is24h
              ? 24
              : max(
                  0,
                  (toMin(close, isClose: true) - toMin(open)) ~/ 60,
                );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: is24h
                      ? AppColors.lime.withValues(alpha: 0.08)
                      : AppColors.ink,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: is24h
                        ? AppColors.lime.withValues(alpha: 0.35)
                        : AppColors.line,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.clock,
                      size: 17,
                      color: AppColors.lime,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Open 24 hours (00:00 – 00:00)',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            'All 24 hourly slots including 00:00 – 06:00',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Toggle(
                      on: is24h,
                      onChanged: (v) => setSt(() {
                        if (v) {
                          open = '00:00';
                          close = '00:00';
                        } else {
                          open = '08:00';
                          close = '23:00';
                        }
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PgSelect(
                      label: 'Opens',
                      value: open,
                      onChanged: (v) => setSt(() => open = v),
                      options: allOpenHourOptions,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PgSelect(
                      label: 'Closes',
                      value: close == '24:00' ? '00:00' : close,
                      onChanged: (v) => setSt(() => close = v),
                      options: allCloseHourOptions,
                    ),
                  ),
                ],
              ),
              if (!valid)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Closing time must be after opening time (or set 00:00 – 00:00 for 24h).',
                    style: TextStyle(fontSize: 12, color: AppColors.bad),
                  ),
                ),
              const SizedBox(height: 18),
              const Text(
                'Quick presets',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pr in const [
                    ('00:00', '00:00', '24h (00:00 – 00:00)'),
                    ('00:00', '06:00', '00:00 – 06:00'),
                    ('08:00', '23:00', '08:00 – 23:00'),
                    ('09:00', '00:00', '09:00 – 00:00'),
                    ('16:00', '00:00', '16:00 – 00:00'),
                    ('10:00', '22:00', '10:00 – 22:00'),
                  ])
                    PgChip(
                      active: open == pr.$1 &&
                          (close == pr.$2 || (pr.$2 == '00:00' && close == '24:00')),
                      onTap: () => setSt(() {
                        open = pr.$1;
                        close = pr.$2;
                      }),
                      child: Text(pr.$3),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Apply to',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PgChip(
                    active: applyScope == 'day',
                    onTap: () => setSt(() => applyScope = 'day'),
                    child: Text('Only ${weekdays[idx]}'),
                  ),
                  PgChip(
                    active: applyScope == 'open',
                    onTap: () => setSt(() => applyScope = 'open'),
                    child: const Text('All open days'),
                  ),
                  PgChip(
                    active: applyScope == 'all7',
                    onTap: () => setSt(() => applyScope = 'all7'),
                    child: Text(is24h ? 'All 7 days (24/7)' : 'All 7 days'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  is24h
                      ? 'Open 24 hours: players will see all 24 hourly slots (00:00 – 23:00) on this day.'
                      : 'Players will see $slotCount hourly slots per pitch ($open – $close) on this day.',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 16),
              PgButton(
                full: true,
                onPressed: valid
                    ? () {
                        final days = switch (applyScope) {
                          'all7' => [for (int k = 0; k < s.hours.length; k++) k],
                          'open' => [
                              for (int k = 0; k < s.hours.length; k++)
                                if (s.hours[k].on) k,
                            ],
                          _ => [idx],
                        };
                        s.setDayHours(
                          days,
                          on: applyScope == 'all7' ? true : null,
                          open: open,
                          close: close == '24:00' ? '00:00' : close,
                        );
                        s.toast(
                          applyScope == 'all7' && is24h
                              ? '24/7 hours saved to database'
                              : 'Hours saved · calendar & players updated',
                        );
                        Navigator.of(sheetCtx).pop();
                      }
                    : null,
                child: const Text('Save hours'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openAddClosure(
    BuildContext context,
    AppStore s,
    int Function(String) affected,
  ) {
    var date = dayKey(7);
    var label = '';
    showPgSheet(
      context: context,
      title: 'Add custom holiday / closed day',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSt) {
          final aff = affected(date);
          final parsedDate = fromKey(date);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Holiday date',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () async {
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      final picked = await showDatePicker(
                        context: sheetCtx,
                        initialDate:
                            parsedDate.isBefore(today) ? today : parsedDate,
                        firstDate: today,
                        lastDate: today.add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setSt(() => date = toKey(picked));
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lime.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.lime.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.calendar,
                            size: 13,
                            color: AppColors.lime,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Pick any date',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.lime,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.calendarOff,
                      size: 15,
                      color: AppColors.warn,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        DateFormat('EEEE, d MMMM yyyy').format(parsedDate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              DateStrip(
                value: date,
                days: 30,
                onChanged: (v) => setSt(() => date = v),
              ),
              const SizedBox(height: 18),
              const Text(
                'Holiday name / reason',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in const [
                    'Eid al-Fitr',
                    'Eid al-Adha',
                    'New Year',
                    'National Holiday',
                    'Turf maintenance',
                    'Private tournament',
                  ])
                    PgChip(
                      active: label == r,
                      onTap: () => setSt(() => label = r),
                      child: Text(r),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Field(
                placeholder: 'Or type your custom holiday name…',
                value: label,
                onChanged: (v) => setSt(() => label = v),
              ),
              if (aff > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.warn.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.warn.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    '$aff booking${aff > 1 ? 's are' : ' is'} scheduled that day — remember to contact the players.',
                    style: const TextStyle(fontSize: 13, color: AppColors.warn),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              PgButton(
                full: true,
                onPressed: label.trim().length < 2
                    ? null
                    : () {
                        s.addClosure(date, label.trim());
                        s.toast(
                          'Custom holiday saved for ${fmtDate(date)}',
                        );
                        Navigator.of(sheetCtx).pop();
                      },
                child: const Text('Save custom holiday & close day'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ReviewsMgmtScreen extends StatefulWidget {
  const ReviewsMgmtScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  State<ReviewsMgmtScreen> createState() => _ReviewsMgmtScreenState();
}

class _ReviewsMgmtScreenState extends State<ReviewsMgmtScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final ids = v.venuePitches.map((p) => p.id).toSet();
    final mine =
        s.reviews.where((r) => ids.contains(r.pitchId) && !r.flagged).toList();
    final live = v.venuePitches.where((p) => p.reviewCount > 0).toList();
    final total = live.fold<int>(0, (a, p) => a + p.reviewCount);
    final avg = live.fold<double>(0, (a, p) => a + p.rating * p.reviewCount) /
        max(1, total);

    final list = mine.where((r) {
      if (_filter == 'All') return true;
      if (_filter == 'Needs reply') return r.reply == null;
      if (_filter == 'Positive') return r.rating >= 4;
      return r.rating <= 3;
    }).toList();

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(title: const Text('Reviews'), onBack: widget.nav.pop),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PgCard(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Column(
                      children: [
                        Text(
                          avg.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                        Rating(value: avg),
                        const SizedBox(height: 4),
                        Text(
                          '$total reviews',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        children: [
                          for (final row in const [
                            (5, 74),
                            (4, 19),
                            (3, 5),
                            (2, 1),
                            (1, 1),
                          ])
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 12,
                                    child: Text(
                                      '${row.$1}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: PgProgress(
                                      value: row.$2.toDouble(),
                                      height: 6,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  SizedBox(
                                    width: 30,
                                    child: Text(
                                      '${row.$2}%',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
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
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final f in const [
                      'All',
                      'Needs reply',
                      'Positive',
                      'Critical',
                    ]) ...[
                      PgChip(
                        active: _filter == f,
                        onTap: () => setState(() => _filter = f),
                        child: Text(f),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (list.isNotEmpty)
                for (final r in list) ...[
                  ReviewItem(
                    r: r,
                    action: Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.only(top: 12),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: AppColors.line)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.pitchById(r.pitchId).name,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          PgButton(
                            size: PgButtonSize.sm,
                            variant: r.reply != null
                                ? PgButtonVariant.ghost
                                : PgButtonVariant.secondary,
                            icon: LucideIcons.messageSquare,
                            onPressed: () => _openReply(context, s, r),
                            child: Text(r.reply != null ? 'Edit reply' : 'Reply'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ]
              else
                const EmptyState(
                  icon: LucideIcons.star,
                  title: 'Nothing here',
                  body: 'No reviews match this filter.',
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _openReply(BuildContext context, AppStore s, Review r) {
    var text = r.reply ?? '';
    showPgSheet(
      context: context,
      title: 'Reply to review',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tpl in const [
                  'Thank you for playing with us!',
                  'Sorry about that — we’re on it.',
                  'See you on the pitch soon!',
                ])
                  PgChip(
                    onTap: () => setSt(() => text = tpl),
                    child: Text(tpl),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextArea(
              value: text,
              onChanged: (v) => setSt(() => text = v),
              placeholder: 'Write a public reply…',
            ),
            const SizedBox(height: 16),
            PgButton(
              full: true,
              onPressed: text.trim().length < 2
                  ? null
                  : () {
                      s.replyReview(r.id, text.trim());
                      Navigator.of(sheetCtx).pop();
                      s.toast('Reply published');
                    },
              child: const Text('Publish reply'),
            ),
          ],
        ),
      ),
    );
  }
}

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String _period = 'weekly';

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final locked = s.plan.id == PlanId.starter;
    final now = DateTime.now();
    final monthLabels = [
      for (int i = 0; i < 6; i++)
        DateFormat('MMM').format(DateTime(now.year, now.month - 5 + i, 1)),
    ];

    final revenueBookings = v.venueBookings
        .where((b) =>
            b.status == BookingStatus.confirmed ||
            b.status == BookingStatus.checkedIn ||
            b.status == BookingStatus.completed)
        .toList();

    final todayKey = dayKey(0);
    final dailyHours = ['16', '17', '18', '19', '20', '21', '22', '23'];
    final dailyVals = <double>[
      for (final h in dailyHours)
        revenueBookings
            .where((b) => b.date == todayKey && b.time.startsWith('$h:'))
            .fold<int>(0, (a, b) => a + b.price)
            .toDouble(),
    ];

    final weeklyVals = <double>[
      for (int i = 0; i < 7; i++)
        revenueBookings
            .where((b) => b.date == dayKey(i - 6))
            .fold<int>(0, (a, b) => a + b.price)
            .toDouble(),
    ];
    final weeklyLabels = [
      for (int i = 0; i < 7; i++)
        DateFormat('EEEEE').format(fromKey(dayKey(i - 6))),
    ];

    final monthlyVals = <double>[
      for (int i = 0; i < 6; i++)
        () {
          final m = DateTime(now.year, now.month - 5 + i, 1);
          return revenueBookings
              .where((b) {
                final dt = fromKey(b.date);
                return dt.year == m.year && dt.month == m.month;
              })
              .fold<int>(0, (a, b) => a + b.price)
              .toDouble();
        }(),
    ];

    final data = switch (_period) {
      'daily' => (
          v: dailyVals,
          l: const ['16h', '17h', '18h', '19h', '20h', '21h', '22h', '23h'],
          total: dailyVals.fold<double>(0, (a, b) => a + b).round(),
          delta: '${revenueBookings.where((b) => b.date == todayKey).length} bookings',
        ),
      'monthly' => (
          v: monthlyVals,
          l: monthLabels,
          total: monthlyVals.fold<double>(0, (a, b) => a + b).round(),
          delta: '${revenueBookings.length} bookings',
        ),
      _ => (
          v: weeklyVals,
          l: weeklyLabels,
          total: weeklyVals.fold<double>(0, (a, b) => a + b).round(),
          delta: '${revenueBookings.length} bookings',
        ),
    };

    final avgBooking = revenueBookings.isEmpty
        ? 0
        : (revenueBookings.fold<int>(0, (a, b) => a + b.price) /
                revenueBookings.length)
            .round();
    final totalSlotsEstimate = max(1, v.livePitches.length * 14 * 7);
    final occupancyPct =
        ((revenueBookings.length / totalSlotsEstimate) * 100).clamp(0, 100).round();

    final done = v.venueBookings
        .where((b) =>
            b.status == BookingStatus.completed ||
            b.status == BookingStatus.checkedIn)
        .length;
    final noShow = v.venueBookings
        .where((b) => b.status == BookingStatus.noShow)
        .length;
    final noShowRate = ((noShow / max(1, done + noShow)) * 100).round();

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Segmented<String>(
          value: _period,
          onChanged: (val) => setState(() => _period = val),
          options: const [
            SegmentedOption(value: 'daily', label: Text('Daily')),
            SegmentedOption(value: 'weekly', label: Text('Weekly')),
            SegmentedOption(value: 'monthly', label: Text('Monthly')),
          ],
        ),
        const SizedBox(height: 16),
        PgCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _period == 'daily'
                    ? 'Today by hour'
                    : _period == 'weekly'
                        ? 'This week'
                        : 'This month',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    fmtDH(data.total),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lime.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      data.delta,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lime,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (data.total <= 0)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Not enough booking data in this period to plot a trend.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                )
              else
                LineChart(values: data.v, labels: data.l, height: 130),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Stat(
                label: 'Bookings',
                value: Text('${v.venueBookings.length}'),
                sub: const Text('Recorded'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Stat(
                label: 'Occupancy',
                value: Text('$occupancyPct%'),
                sub: Text('${v.livePitches.length} live pitches'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Stat(
                label: 'Avg. booking',
                value: Text(fmtDH(avgBooking)),
                sub: const Text('Per reservation'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Stat(
                label: 'No-show rate',
                value: Text('$noShowRate%'),
                sub: Text('$noShow this week'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const Text(
          'Most popular time slots',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.fg,
          ),
        ),
        const SizedBox(height: 12),
        PgCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (final row in const [
                ('21:00', 96),
                ('20:00', 92),
                ('22:00', 81),
                ('19:00', 74),
                ('18:00', 52),
                ('17:00', 31),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: Text(
                          row.$1,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: row.$2 / 100.0,
                            child: Container(
                              height: 24,
                              padding: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: AppColors.forest,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              alignment: Alignment.centerRight,
                              child: Text(
                                '${row.$2}%',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.lime,
                                ),
                              ),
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
        const SizedBox(height: 28),
        const Text(
          'Pitch performance',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.fg,
          ),
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < v.livePitches.length; i++) ...[
          () {
            final p = v.livePitches[i];
            final rev = i < 2 ? [31200, 20900][i] : 8400;
            final occ = i < 2 ? [82, 66][i] : 40;
            return PgCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: PitchPhoto(
                      source: p.images.firstOrNull,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              p.name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            Text(
                              fmtDH(rev),
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.fg,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        PgProgress(value: occ.toDouble(), height: 6),
                        const SizedBox(height: 4),
                        Text(
                          '$occ% occupancy · ${s.availableCount(p.id)} free today · ${p.rating.toStringAsFixed(1)}★',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }(),
          const SizedBox(height: 10),
        ],
      ],
    );

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(
          title: const Text('Revenue & analytics'),
          onBack: widget.nav.pop,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Stack(
            children: [
              IgnorePointer(
                ignoring: locked,
                child: ImageFiltered(
                  imageFilter: locked
                      ? ImageFilter.blur(sigmaX: 4, sigmaY: 4)
                      : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                  child: body,
                ),
              ),
              if (locked)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 80,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.lime.withValues(alpha: 0.25),
                      ),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, blurRadius: 24),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            LucideIcons.lock,
                            size: 22,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Analytics is a Pro feature',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Unlock revenue trends, peak hours and pitch performance.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        PgButton(
                          full: true,
                          onPressed: () => widget.nav.push('plans'),
                          child: const Text('Upgrade to Pro · 199 DH'),
                        ),
                      ],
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

class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final pl = planById(s.plan.id);
    final now = DateTime.now();
    final renewDate = DateTime(now.year, now.month + 1, 1);
    final renew = DateFormat('d MMMM y').format(renewDate);
    final price =
        s.plan.billing == BillingCycle.yearly ? yearlyPrice(pl.monthly) : pl.monthly;

    final invoices = [
      for (int i = 0; i < 4; i++)
        (
          id: 'INV-2025-${(42 - i).toString().padLeft(4, '0')}',
          date: DateFormat('d MMM y').format(DateTime(now.year, now.month - i, 1)),
          amount: i == 0 ? price : 199,
        ),
    ];

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(title: const Text('Subscription'), onBack: nav.pop),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.forest, Color(0xFF0F1C14)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.lime.withValues(alpha: 0.25),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned(
                      right: -16,
                      top: -16,
                      child: Icon(
                        LucideIcons.sparkles,
                        size: 80,
                        color: AppColors.lime.withValues(alpha: 0.1),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Tag(tone: TagTone.lime, child: Text('Active')),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '${pl.name} plan',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            '${NumberFormat('#,##0').format(price)} DH / ${s.plan.billing == BillingCycle.yearly ? 'year' : 'month'} · renews $renew',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.fg.withValues(alpha: 0.7),
                            ),
                          ),
                          const SizedBox(height: 20),
                          _usageBar(
                            'Pitches',
                            v.venuePitches.length,
                            pl.pitches,
                          ),
                          const SizedBox(height: 12),
                          _usageBar('Staff seats', s.staff.length, pl.staff),
                          const SizedBox(height: 20),
                          PgButton(
                            full: true,
                            icon: LucideIcons.zap,
                            onPressed: () => nav.push('plans'),
                            child: const Text('Upgrade or change plan'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Billing history',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              PgCard(
                clip: true,
                child: Column(
                  children: [
                    for (int i = 0; i < invoices.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: i < invoices.length - 1
                            ? const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.line),
                                ),
                              )
                            : null,
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                LucideIcons.receipt,
                                size: 17,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    invoices[i].date,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  Text(
                                    invoices[i].id,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${invoices[i].amount} DH',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const StatusBadge(status: 'paid'),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                final receipt =
                                    'SIR TL3B Invoice ${invoices[i].id}\n'
                                    'Venue: ${s.business.name}\n'
                                    'Plan: ${pl.name}\n'
                                    'Date: ${invoices[i].date}\n'
                                    'Amount: ${invoices[i].amount} DH (Paid)';
                                Clipboard.setData(ClipboardData(text: receipt));
                                s.toast('Invoice ${invoices[i].id} copied to clipboard');
                              },
                              child: const Icon(
                                LucideIcons.download,
                                size: 17,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PgCard(
                clip: true,
                child: Column(
                  children: [
                    ListRow(
                      icon: LucideIcons.creditCard,
                      title: 'Payment method',
                      subtitle: 'Bank transfer · CIH Bank',
                      onTap: () => showPgSheet(
                        context: context,
                        title: 'Payment method',
                        builder: (sheetCtx) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const PgCard(
                              padding: EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Active billing method',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Bank transfer · CIH Bank (MAD)\n'
                                    'Matches are paid in cash directly at your desk — 0% booking commission.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.45,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            PgButton(
                              full: true,
                              onPressed: () {
                                Navigator.of(sheetCtx).pop();
                                nav.push('plans');
                              },
                              child: const Text('Change subscription plan'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ListRow(
                      icon: LucideIcons.logOut,
                      title: 'Cancel subscription',
                      danger: true,
                      isLast: true,
                      onTap: () => showPgDialog(
                        context: context,
                        title: 'Cancel subscription?',
                        body:
                            'Your pitches stay live until $renew. After that, new bookings are paused.',
                        confirmLabel: 'Cancel plan',
                        tone: PgButtonVariant.danger,
                        onConfirm: () => s.toast(
                          'Subscription ends on $renew',
                          ToastTone.info,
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
    );
  }

  Widget _usageBar(String label, int used, int maxSeats) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.fg.withValues(alpha: 0.7),
              ),
            ),
            Text(
              '$used / ${maxSeats > 90 ? '∞' : maxSeats}',
              style: const TextStyle(fontSize: 12, color: AppColors.fg),
            ),
          ],
        ),
        const SizedBox(height: 6),
        PgProgress(value: (used / min(maxSeats, 10)) * 100),
      ],
    );
  }
}

class ChangePlanScreen extends StatefulWidget {
  const ChangePlanScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  State<ChangePlanScreen> createState() => _ChangePlanScreenState();
}

class _ChangePlanScreenState extends State<ChangePlanScreen> {
  late PlanSelection _v;

  @override
  void initState() {
    super.initState();
    _v = context.read<AppStore>().plan;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final same = _v.id == s.plan.id && _v.billing == s.plan.billing;

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          onPressed: same
              ? null
              : () {
                  s.setPlan(_v.id, _v.billing);
                  s.toast('You’re now on ${planById(_v.id).name}');
                  widget.nav.pop();
                },
          child: Text(
            same ? 'Current plan' : 'Switch to ${planById(_v.id).name}',
          ),
        ),
      ),
      children: [
        TopBar(title: const Text('Change plan'), onBack: widget.nav.pop),
        PlansPicker(
          value: _v,
          current: s.plan.id,
          onChanged: (val) => setState(() => _v = val),
        ),
      ],
    );
  }
}

class BusinessSettingsScreen extends StatefulWidget {
  const BusinessSettingsScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  State<BusinessSettingsScreen> createState() => _BusinessSettingsScreenState();
}

class _BusinessSettingsScreenState extends State<BusinessSettingsScreen> {
  late BusinessSettingsData _d;

  @override
  void initState() {
    super.initState();
    _d = context.read<AppStore>().business;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          onPressed: () {
            s.setBusiness(_d);
            s.toast('Business settings saved');
          },
          child: const Text('Save settings'),
        ),
      ),
      children: [
        TopBar(
          title: const Text('Business settings'),
          onBack: widget.nav.pop,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            children: [
              Field(
                label: 'Business name',
                icon: LucideIcons.store,
                value: _d.name,
                onChanged: (v) => setState(() => _d = _d.copyWith(name: v)),
              ),
              const SizedBox(height: 12),
              Field(
                label: 'Business email',
                icon: LucideIcons.mail,
                value: _d.email,
                onChanged: (v) => setState(() => _d = _d.copyWith(email: v)),
              ),
              const SizedBox(height: 12),
              PgSelect(
                label: 'City',
                value: _d.city,
                onChanged: (v) => setState(() => _d = _d.copyWith(city: v)),
                options: cities,
              ),
              const SizedBox(height: 12),
              Field(
                label: 'Address',
                icon: LucideIcons.mapPin,
                value: _d.address,
                onChanged: (v) => setState(() => _d = _d.copyWith(address: v)),
              ),
              const SizedBox(height: 24),
              SettingsGroup(
                title: 'Bookings',
                children: [
                  ListRow(
                    icon: LucideIcons.zap,
                    title: 'Auto-accept requests',
                    subtitle: 'Confirm app bookings instantly',
                    right: Toggle(
                      on: _d.autoAccept,
                      onChanged: (v) =>
                          setState(() => _d = _d.copyWith(autoAccept: v)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Free cancellation window',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.fg,
                          ),
                        ),
                        const SizedBox(height: 8),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 2.6,
                          children: [
                            for (final p in const ['2h', '6h', '24h'])
                              PgChip(
                                active: _d.policy == p,
                                onTap: () =>
                                    setState(() => _d = _d.copyWith(policy: p)),
                                child: Text('$p before'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SettingsGroup(
                title: 'Workspace',
                children: [
                  ListRow(
                    icon: LucideIcons.house,
                    title: 'Switch to Player workspace',
                    onTap: () => s.go(Role.player, 'home'),
                  ),
                  ListRow(
                    icon: LucideIcons.logOut,
                    title: 'Leave owner workspace',
                    subtitle: 'Restart owner onboarding (demo)',
                    danger: true,
                    isLast: true,
                    onTap: () => showPgDialog(
                      context: context,
                      title: 'Restart owner onboarding?',
                      body:
                          'Your demo data stays intact. You’ll see the registration flow again.',
                      confirmLabel: 'Restart',
                      onConfirm: () => s.setFlag(ownerOnboarded: false),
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
