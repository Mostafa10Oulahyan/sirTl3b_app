import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';

/// Owner-only Call Settings screen.
///
/// Controls who is authorized to place and receive booking-based voice calls
/// for the active tenant:
///   1. Owner only (default)
///   2. Owner + selected active Staff members of the same tenant
///
/// Never displays demo/static staff; strictly lists real active staff members
/// from Supabase `tenant_members`. Backend `set_tenant_call_settings` enforces
/// Owner-only writes.
class OwnerCallSettingsScreen extends StatefulWidget {
  const OwnerCallSettingsScreen({super.key, required this.nav});
  final NavStack nav;

  @override
  State<OwnerCallSettingsScreen> createState() =>
      _OwnerCallSettingsScreenState();
}

class _OwnerCallSettingsScreenState extends State<OwnerCallSettingsScreen> {
  late CallDelegationMode _mode;
  late Set<String> _selectedIds;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cfg = context.read<AppStore>().tenantCallSettings;
    _mode = cfg.mode;
    _selectedIds = Set<String>.from(cfg.authorizedMemberIds);
  }

  Future<void> _save(AppStore s) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await s.saveTenantCallSettings(
        mode: _mode,
        authorizedMemberIds:
            _mode == CallDelegationMode.ownerAndStaff
                ? _selectedIds.toList()
                : const [],
      );
      if (mounted) {
        setState(() => _saving = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final activeStaff = s.staff
        .where((m) => !m.isOwner && m.status == StaffStatus.active)
        .toList();
    final authorizedStaff = activeStaff
        .where((m) => _selectedIds.contains(m.id))
        .toList();

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          loading: _saving,
          onPressed: _saving ? null : () => _save(s),
          child: Text(_saving ? 'Saving call settings…' : 'Save call settings'),
        ),
      ),
      children: [
        TopBar(
          title: const Text('Call settings'),
          subtitle: s.activeTenant.name,
          onBack: widget.nav.pop,
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'CALL RECIPIENTS & DELEGATION',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.4,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _modeCard(
                    title: 'Owner only (default)',
                    subtitle:
                        'Only you can call players on pending or accepted bookings and receive player calls.',
                    icon: LucideIcons.shieldCheck,
                    selected: _mode == CallDelegationMode.ownerOnly,
                    onTap: () => setState(
                      () => _mode = CallDelegationMode.ownerOnly,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _modeCard(
                    title: 'Owner + selected Staff',
                    subtitle:
                        'Keep full Owner call access and authorize selected active staff members for this tenant.',
                    icon: LucideIcons.users,
                    selected: _mode == CallDelegationMode.ownerAndStaff,
                    onTap: () => setState(
                      () => _mode = CallDelegationMode.ownerAndStaff,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'AUTHORIZED RECIPIENTS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.4,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  PgCard(
                    padding: const EdgeInsets.all(14),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        const Tag(
                          tone: TagTone.lime,
                          child: Text('Owner (always authorized)'),
                        ),
                        if (_mode == CallDelegationMode.ownerAndStaff)
                          for (final m in authorizedStaff)
                            Tag(
                              child: Text('${m.name} · ${m.role.label}'),
                            ),
                      ],
                    ),
                  ),
                  if (_mode == CallDelegationMode.ownerAndStaff) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'SELECT ACTIVE STAFF',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (activeStaff.isEmpty)
                      PgCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const EmptyState(
                              icon: LucideIcons.userPlus,
                              title: 'No active staff members',
                              body:
                                  'Invite active staff members in Staff & roles first to delegate booking calls.',
                            ),
                            const SizedBox(height: 12),
                            PgButton(
                              size: PgButtonSize.sm,
                              variant: PgButtonVariant.secondary,
                              onPressed: () => widget.nav.push('staff'),
                              child: const Text('Go to Staff & roles'),
                            ),
                          ],
                        ),
                      )
                    else
                      PgCard(
                        clip: true,
                        child: Column(
                          children: [
                            for (int i = 0; i < activeStaff.length; i++)
                              () {
                                final m = activeStaff[i];
                                final enabled = _selectedIds.contains(m.id);
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: i < activeStaff.length - 1
                                      ? const BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(
                                              color: AppColors.line,
                                            ),
                                          ),
                                        )
                                      : null,
                                  child: Row(
                                    children: [
                                      Avatar(name: m.name, size: 38),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              m.name,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.fg,
                                              ),
                                            ),
                                            Text(
                                              m.role.label,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (enabled)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(right: 10),
                                          child: GestureDetector(
                                            onTap: () => setState(
                                              () => _selectedIds.remove(m.id),
                                            ),
                                            child: const Text(
                                              'Revoke',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.bad,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Toggle(
                                        on: enabled,
                                        onChanged: (v) => setState(() {
                                          if (v) {
                                            _selectedIds.add(m.id);
                                          } else {
                                            _selectedIds.remove(m.id);
                                          }
                                        }),
                                      ),
                                    ],
                                  ),
                                );
                              }(),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          LucideIcons.phoneCall,
                          size: 16,
                          color: AppColors.lime,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Calls run over encrypted WebRTC internet audio (no phone numbers). Pending bookings allow Venue → Player calls only; Accepted bookings allow two-way calls; Cancelled/Refused bookings immediately block calls.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(fontSize: 12, color: AppColors.bad),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _modeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.lime.withValues(alpha: 0.08)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.lime : AppColors.line,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: selected ? AppColors.lime : AppColors.raised,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 18,
                color: selected ? AppColors.ink : AppColors.fg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected ? LucideIcons.circleCheck : LucideIcons.circle,
              size: 20,
              color: selected ? AppColors.lime : AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
