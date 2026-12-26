import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/clerk_auth_service.dart';
import '../../core/i18n/app_l10n.dart';
import '../../core/location/location_service.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';
import 'player_home_explore.dart';

const int _baseGames = 18;

class AchievementItem {
  const AchievementItem({
    required this.id,
    required this.icon,
    required this.name,
    required this.desc,
    required this.cur,
    required this.target,
  });

  final String id;
  final IconData icon;
  final String name;
  final String desc;
  final int cur;
  final int target;

  bool get done => cur >= target;
}

class PlayerStatsData {
  const PlayerStatsData({
    required this.mine,
    required this.completed,
    required this.games,
    required this.myReviews,
    required this.xp,
    required this.levelName,
    required this.levelAt,
    required this.levelIndex,
    required this.nextName,
    required this.nextAt,
    required this.achievements,
    required this.unlocked,
    required this.citiesCount,
  });

  final List<Booking> mine;
  final List<Booking> completed;
  final int games;
  final int myReviews;
  final int xp;
  final String levelName;
  final int levelAt;
  final int levelIndex;
  final String? nextName;
  final int? nextAt;
  final List<AchievementItem> achievements;
  final int unlocked;
  final int citiesCount;
}

PlayerStatsData computePlayerStats(AppStore s) {
  final mine = playerBookingsOf(s);
  final completed =
      mine.where((b) => b.status == BookingStatus.completed).toList();
  final baseOffset = s.isProductionMode ? 0 : _baseGames;
  final games = baseOffset + completed.length;
  final myReviews =
      s.reviews.where((r) => r.author == s.profile.name).length;
  final xp = games * 100 + myReviews * 50;

  const levels = [
    ('Rookie', 0),
    ('Amateur', 800),
    ('Regular', 1600),
    ('Pro', 3000),
    ('Legend', 5000),
  ];
  final reached = levels.where((l) => xp >= l.$2).toList();
  final li = reached.length - 1;
  final curLevel = levels[li];
  final nextLevel = li + 1 < levels.length ? levels[li + 1] : null;

  final citySet = <String>{
    for (final b in completed)
      if (s.maybePitchById(b.pitchId)?.city != null)
        s.maybePitchById(b.pitchId)!.city,
    if (!s.isProductionMode) 'Casablanca',
  };
  final atlas = (s.isProductionMode ? 0 : 3) +
      completed.where((b) => b.pitchId == 'p1').length;
  final night = (s.isProductionMode ? 0 : 3) +
      completed.where((b) => hourOf(b.time) >= 21).length;

  final achievements = [
    AchievementItem(
      id: 'first',
      icon: LucideIcons.target,
      name: 'First Match',
      desc: 'Complete your first booking',
      cur: games,
      target: 1,
    ),
    AchievementItem(
      id: 'regular',
      icon: LucideIcons.repeat2,
      name: 'Regular Player',
      desc: 'Play 10 matches',
      cur: games,
      target: 10,
    ),
    AchievementItem(
      id: 'lover',
      icon: LucideIcons.heart,
      name: 'Football Lover',
      desc: 'Play 25 matches',
      cur: games,
      target: 25,
    ),
    AchievementItem(
      id: 'loyal',
      icon: LucideIcons.medal,
      name: 'Loyal Player',
      desc: 'Play 5 times at the same venue',
      cur: atlas,
      target: 5,
    ),
    AchievementItem(
      id: 'night',
      icon: LucideIcons.moon,
      name: 'Night Owl',
      desc: 'Play 5 matches after 21:00',
      cur: night,
      target: 5,
    ),
    AchievementItem(
      id: 'explorer',
      icon: LucideIcons.globe,
      name: 'Explorer',
      desc: 'Play in 3 different cities',
      cur: citySet.length,
      target: 3,
    ),
    AchievementItem(
      id: 'critic',
      icon: LucideIcons.star,
      name: 'Trusted Reviewer',
      desc: 'Write 3 reviews',
      cur: myReviews,
      target: 3,
    ),
    AchievementItem(
      id: 'streak',
      icon: LucideIcons.flame,
      name: 'On Fire',
      desc: 'Play 4 weeks in a row',
      cur: s.isProductionMode ? 0 : 4,
      target: 4,
    ),
  ];

  return PlayerStatsData(
    mine: mine,
    completed: completed,
    games: games,
    myReviews: myReviews,
    xp: xp,
    levelName: curLevel.$1,
    levelAt: curLevel.$2,
    levelIndex: li + 1,
    nextName: nextLevel?.$1,
    nextAt: nextLevel?.$2,
    achievements: achievements,
    unlocked: achievements.where((a) => a.done).length,
    citiesCount: citySet.length,
  );
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.ctx});
  final PlayerCtx ctx;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final st = computePlayerStats(s);
    final xpPct = st.nextAt != null
        ? ((st.xp - st.levelAt) / (st.nextAt! - st.levelAt)) * 100
        : 100.0;

    return Screen(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 112,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.forest, Color(0xFF18301F), AppColors.ink],
                ),
              ),
            ),
            Positioned(
              right: 16,
              top: 16,
              child: PgIconButton(
                icon: LucideIcons.settings,
                label: 'Settings',
                onPressed: () => ctx.nav.push('settings'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 64, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.ink, width: 4),
                        ),
                        child: Avatar(
                          name: s.profile.name,
                          size: 88,
                          tone: AvatarTone.lime,
                          imageUrl: s.profile.avatarUrl,
                          imageBytes: s.localAvatarBytes,
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: GestureDetector(
                          onTap: () => ctx.nav.push('editProfile'),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.raised,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: AppColors.ink, width: 2),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.camera,
                              size: 15,
                              color: AppColors.fg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.profile.name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 14,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${s.profile.city} · ${s.profile.position}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (s.profile.bio != null &&
                      s.profile.bio!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      s.profile.bio!.trim(),
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: AppColors.fg,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: s.profile.emailVerified
                              ? AppColors.lime.withValues(alpha: 0.12)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: s.profile.emailVerified
                                ? AppColors.lime.withValues(alpha: 0.35)
                                : AppColors.line,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              s.profile.emailVerified
                                  ? LucideIcons.mailCheck
                                  : LucideIcons.mail,
                              size: 12,
                              color: s.profile.emailVerified
                                  ? AppColors.lime
                                  : AppColors.muted,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              s.profile.emailVerified
                                  ? 'Email verified'
                                  : 'Email unverified',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: s.profile.emailVerified
                                    ? AppColors.lime
                                    : AppColors.muted,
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
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                _statCol(
                  '${s.isProductionMode ? st.mine.length : st.mine.length + 20}',
                  l10n('profile.bookings'),
                ),
                Container(width: 1, height: 34, color: AppColors.line),
                _statCol(
                  '${st.games}',
                  l10n('profile.games_played'),
                ),
                Container(width: 1, height: 34, color: AppColors.line),
                _statCol(
                  '${st.myReviews}',
                  l10n('profile.reviews'),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: PgCard(
            onTap: () => ctx.nav.push('journey'),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                        LucideIcons.trophy,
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
                            'Level ${st.levelIndex}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          Text(
                            st.levelName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: AppColors.fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${NumberFormat('#,##0').format(st.xp)} XP',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lime,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PgProgress(value: xpPct),
                const SizedBox(height: 8),
                Text(
                  st.nextAt != null
                      ? '${NumberFormat('#,##0').format(st.nextAt! - st.xp)} XP to ${st.nextName}'
                      : 'Max level reached',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: PlayerReliabilityCard(
            reliability: s.reliabilityForPlayer(),
          ),
        ),
        Section(
          title: 'Achievements',
          action: '${st.unlocked}/${st.achievements.length}',
          onAction: () => ctx.nav.push('achievements'),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < st.achievements.length; i++) ...[
                  _AchievementBadge(
                    a: st.achievements[i],
                    small: true,
                    onTap: () => ctx.nav.push('achievements'),
                  ),
                  if (i < st.achievements.length - 1) const SizedBox(width: 10),
                ],
              ],
            ),
          ),
        ),
        Section(
          title: l10n('settings.account'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: PgCard(
              clip: true,
              child: Column(
                children: [
                  ListRow(
                    icon: LucideIcons.user,
                    title: l10n('profile.edit'),
                    subtitle: s.profile.email,
                    onTap: () => ctx.nav.push('editProfile'),
                  ),
                  ListRow(
                    icon: LucideIcons.bell,
                    title: l10n('profile.notifications'),
                    onTap: () => ctx.nav.push('notifications'),
                  ),
                  ListRow(
                    icon: LucideIcons.languages,
                    title: l10n('settings.language'),
                    subtitle: AppL10n.labelFor(s.localeCode),
                    onTap: () => _openLanguageSheet(context, s),
                  ),
                  ListRow(
                    icon: LucideIcons.settings,
                    title: l10n('profile.settings'),
                    onTap: () => ctx.nav.push('settings'),
                  ),
                  ListRow(
                    icon: LucideIcons.building2,
                    title: l10n('profile.spaces'),
                    subtitle: s.authorizedWorkspaces.isNotEmpty
                        ? '${s.activeTenant.name} · ${l10n('spaces.title')}'
                        : l10n('profile.spaces_sub_empty'),
                    onTap: () => showWorkspaceSwitcherSheet(context),
                  ),
                  ListRow(
                    icon: LucideIcons.circleHelp,
                    title: l10n('profile.help'),
                    onTap: () => _openHelpSupportSheet(context, s),
                  ),
                  ListRow(
                    icon: LucideIcons.logOut,
                    title: l10n('profile.sign_out'),
                    danger: true,
                    isLast: true,
                    right: const SizedBox.shrink(),
                    onTap: () {
                      final clerk = context.read<ClerkAuthService>();
                      showPgDialog(
                        context: context,
                        title: '${l10n('profile.sign_out')}?',
                        body:
                            'You can sign back in anytime with Clerk (email/password or Google).',
                        confirmLabel: l10n('profile.sign_out'),
                        tone: PgButtonVariant.danger,
                        onConfirm: () {
                          unawaited(clerk.signOut().whenComplete(() {
                            s.setFlag(playerAuthed: false);
                          }));
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Text(
            'SIR TL3B v1.0 · Made in Morocco',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _statCol(String val, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(
            val,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.fg,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _AchievementBadge extends StatelessWidget {
  const _AchievementBadge({
    required this.a,
    this.small = false,
    this.onTap,
  });

  final AchievementItem a;
  final bool small;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final done = a.done;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: small ? 92 : null,
        padding: EdgeInsets.all(small ? 12 : 16),
        decoration: BoxDecoration(
          color: done
              ? AppColors.lime.withValues(alpha: 0.06)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: done ? AppColors.lime.withValues(alpha: 0.25) : AppColors.line,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: small ? 44 : 56,
              height: small ? 44 : 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done
                    ? AppColors.lime
                    : Colors.white.withValues(alpha: 0.06),
              ),
              alignment: Alignment.center,
              child: Icon(
                a.icon,
                size: small ? 20 : 24,
                color: done ? AppColors.ink : AppColors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              a.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: small ? 12 : 14,
                fontWeight: FontWeight.w600,
                height: 1.2,
                color: done
                    ? AppColors.fg
                    : AppColors.fg.withValues(alpha: 0.6),
              ),
            ),
            if (!small) ...[
              const SizedBox(height: 4),
              Text(
                a.desc,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              if (done)
                const Text(
                  'Unlocked',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lime,
                  ),
                )
              else ...[
                PgProgress(value: (a.cur / a.target) * 100, height: 6),
                const SizedBox(height: 6),
                Text(
                  '${a.cur}/${a.target}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class JourneyScreen extends StatelessWidget {
  const JourneyScreen({super.key, required this.ctx});
  final PlayerCtx ctx;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final st = computePlayerStats(s);
    final pct = st.nextAt != null
        ? ((st.xp - st.levelAt) / (st.nextAt! - st.levelAt)) * 100
        : 100.0;
    final now = DateTime.now();
    final monthLabels = [
      for (int i = 0; i < 6; i++)
        DateFormat('MMM').format(DateTime(now.year, now.month - 5 + i, 1)),
    ];

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(title: const Text('Football journey'), onBack: ctx.nav.pop),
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
                    colors: [AppColors.forest, Color(0xFF0F1D14)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.lime.withValues(alpha: 0.2),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned(
                      right: -40,
                      top: 0,
                      bottom: 0,
                      width: 180,
                      child: Opacity(
                        opacity: 0.22,
                        child: Image.asset(AppImages.action, fit: BoxFit.cover),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LEVEL ${st.levelIndex}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.68,
                              color: AppColors.lime,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            st.levelName,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.5,
                              color: AppColors.fg,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${NumberFormat('#,##0').format(st.xp)} XP total',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.fg.withValues(alpha: 0.7),
                            ),
                          ),
                          const SizedBox(height: 20),
                          PgProgress(value: pct),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                st.levelName,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.fg.withValues(alpha: 0.6),
                                ),
                              ),
                              Text(
                                st.nextAt != null
                                    ? '${st.nextName} · ${NumberFormat('#,##0').format(st.nextAt)} XP'
                                    : 'Max',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.fg.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PlayerReliabilityCard(
                reliability: s.reliabilityForPlayer(),
                compact: true,
              ),
              const SizedBox(height: 16),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: [
                  _journeyStat('Games played', st.games, LucideIcons.target),
                  _journeyStat(
                    'Hours on pitch',
                    (st.completed.fold<int>(0, (a, b) => a + b.duration) / 60)
                        .round(),
                    LucideIcons.clock,
                  ),
                  _journeyStat(
                    'Venues visited',
                    st.completed.map((b) => b.pitchId).toSet().length,
                    LucideIcons.mapPin,
                  ),
                  _journeyStat('Cities', st.citiesCount, LucideIcons.globe),
                ],
              ),
              const SizedBox(height: 16),
              PgCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Games per month',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: AppColors.fg,
                          ),
                        ),
                        Text(
                          'Last 6 months',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    () {
                      final now = DateTime.now();
                      final monthlyCounts = <double>[
                        for (int i = 0; i < 6; i++)
                          () {
                            final m = DateTime(now.year, now.month - 5 + i, 1);
                            return st.completed
                                .where((b) {
                                  final dt = fromKey(b.date);
                                  return dt.year == m.year &&
                                      dt.month == m.month;
                                })
                                .length
                                .toDouble();
                          }(),
                      ];
                      final hasGames = monthlyCounts.any((v) => v > 0);
                      if (!hasGames) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'No completed matches recorded in the last 6 months yet.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        );
                      }
                      return BarChart(
                        values: monthlyCounts,
                        labels: monthLabels,
                        height: 110,
                        format: (v) => '${v.round()} games',
                      );
                    }(),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Milestones',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 12),
              for (final a in st.achievements.take(4)) ...[
                PgCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: a.done
                              ? AppColors.lime
                              : Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          a.icon,
                          size: 18,
                          color: a.done ? AppColors.ink : AppColors.muted,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  a.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Text(
                                  '${a.cur < a.target ? a.cur : a.target}/${a.target}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            PgProgress(
                              value: (a.cur / a.target) * 100,
                              height: 6,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 18),
              const Text(
                'Activity history',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 12),
              PgCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    for (final b in st.completed)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.line),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.circleCheck,
                              size: 18,
                              color: AppColors.ok,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.pitchById(b.pitchId).name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  Text(
                                    '${fmtDate(b.date)} · ${b.duration} min',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Text(
                              '+100 XP',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.lime,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.award,
                            size: 18,
                            color: AppColors.lime,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Unlocked Regular Player',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.fg,
                                  ),
                                ),
                                Text(
                                  '10 matches played',
                                  style: TextStyle(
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _journeyStat(String label, int val, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, size: 18, color: AppColors.lime),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$val',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key, required this.ctx});
  final PlayerCtx ctx;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final st = computePlayerStats(s);

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(
          title: const Text('Achievements'),
          subtitle: '${st.unlocked} of ${st.achievements.length} unlocked',
          onBack: ctx.nav.pop,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.85,
            ),
            itemCount: st.achievements.length,
            itemBuilder: (_, i) {
              final a = st.achievements[i];
              return _AchievementBadge(
                a: a,
                onTap: () => showPgSheet(
                  context: context,
                  builder: (_) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: a.done
                                ? AppColors.lime
                                : Colors.white.withValues(alpha: 0.06),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            a.icon,
                            size: 34,
                            color: a.done ? AppColors.ink : AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          a.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppColors.fg,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          a.desc,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: 200,
                          child: PgProgress(value: (a.cur / a.target) * 100),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          a.done
                              ? 'Unlocked · +200 XP'
                              : '${a.cur} of ${a.target} — keep playing!',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                a.done ? FontWeight.w600 : FontWeight.w400,
                            color: a.done ? AppColors.lime : AppColors.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.ctx});
  final PlayerCtx ctx;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late PlayerProfile _d;
  bool _saving = false;
  bool _uploadingPhoto = false;
  bool _detectingLocation = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _d = context.read<AppStore>().profile;
  }

  Future<void> _pickAndUploadPhoto(AppStore s) async {
    if (_uploadingPhoto) return;
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 84,
      );
      if (picked == null) return;
      setState(() => _uploadingPhoto = true);
      final bytes = await picked.readAsBytes();
      final nameParts = picked.name.split('.');
      final ext = nameParts.length > 1 ? nameParts.last : 'jpg';
      final url = await s.uploadPlayerAvatar(bytes: bytes, extension: ext);
      if (!mounted) return;
      if (url != null) {
        setState(() => _d = _d.copyWith(avatarUrl: url));
      }
    } catch (e) {
      if (!mounted) return;
      s.toast('Could not upload photo: $e', ToastTone.error);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _detectLocalCity(AppStore s) async {
    if (_detectingLocation) return;
    setState(() => _detectingLocation = true);
    try {
      final detected = await LocationService.detectCurrentLocation();
      if (!mounted) return;
      if (detected != null && detected.error == null && detected.hasCity) {
        setState(() => _d = _d.copyWith(city: detected.city!));
        await s.setUserLocation(
          lat: detected.lat,
          lng: detected.lng,
          city: detected.city,
        );
        s.toast('Detected city: ${detected.city}');
      } else {
        s.toast(
          detected?.error ?? 'Could not detect your local city.',
          ToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _detectingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final cityOptions = [
      ...cities,
      if (_d.city.trim().isNotEmpty && !cities.contains(_d.city.trim()))
        _d.city.trim(),
    ];
    final selectedCity =
        cityOptions.contains(_d.city) ? _d.city : cityOptions.first;

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          loading: _saving,
          onPressed: _saving
              ? null
              : () async {
                  setState(() => _saving = true);
                  try {
                    final clerkSynced = await s
                        .savePlayerProfile(_d.copyWith(city: selectedCity));
                    if (!mounted) return;
                    if (clerkSynced || s.useMockData) {
                      s.toast(
                        s.useMockData
                            ? 'Profile updated'
                            : 'Profile saved & synced to Clerk',
                      );
                    }
                    widget.ctx.nav.pop();
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
          child: Text(_saving ? 'Saving…' : 'Save changes'),
        ),
      ),
      children: [
        TopBar(title: const Text('Edit profile'), onBack: widget.ctx.nav.pop),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () => _pickAndUploadPhoto(s),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Avatar(
                            name: _d.name.isEmpty ? 'P' : _d.name,
                            size: 88,
                            tone: AvatarTone.lime,
                            imageUrl: _d.avatarUrl ?? s.profile.avatarUrl,
                            imageBytes: s.localAvatarBytes,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: AppColors.lime,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.ink,
                                  width: 2.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: _uploadingPhoto
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.ink,
                                      ),
                                    )
                                  : const Icon(
                                      LucideIcons.camera,
                                      size: 14,
                                      color: AppColors.ink,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => _pickAndUploadPhoto(s),
                      child: Text(
                        _uploadingPhoto ? 'Uploading photo…' : 'Upload photo',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.lime,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Field(
                label: 'Full name',
                icon: LucideIcons.user,
                value: _d.name,
                onChanged: (v) => setState(() => _d = _d.copyWith(name: v)),
              ),
              const SizedBox(height: 16),
              Field(
                label: 'Email',
                icon: LucideIcons.mail,
                value: _d.email,
                readOnly: true,
              ),
              const SizedBox(height: 16),
              PgSelect(
                label: 'City',
                value: selectedCity,
                onChanged: (v) => setState(() => _d = _d.copyWith(city: v)),
                options: cityOptions,
              ),
              const SizedBox(height: 10),
              PgButton(
                variant: PgButtonVariant.outline,
                size: PgButtonSize.sm,
                icon: LucideIcons.navigation,
                loading: _detectingLocation,
                onPressed: () => _detectLocalCity(s),
                child: const Text('Use my local GPS location'),
              ),
              const SizedBox(height: 16),
              TextArea(
                label: 'Bio (optional)',
                placeholder: 'Tell other players about your game style…',
                value: _d.bio ?? '',
                rows: 3,
                onChanged: (v) => setState(
                  () => _d = _d.copyWith(
                    bio: v.length > 500 ? v.substring(0, 500) : v,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Preferred position',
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
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 4.0,
                children: [
                  for (final pos in [
                    'Goalkeeper',
                    'Defender',
                    'Midfielder',
                    'Forward',
                  ])
                    PgChip(
                      active: _d.position == pos,
                      onTap: () =>
                          setState(() => _d = _d.copyWith(position: pos)),
                      child: Text(pos),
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

class PlayerSettingsScreen extends StatelessWidget {
  const PlayerSettingsScreen({super.key, required this.ctx});
  final PlayerCtx ctx;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final st = s.settings;

    return Screen(
      animate: ScreenAnimation.pushIn,
      children: [
        TopBar(title: Text(l10n('settings.title')), onBack: ctx.nav.pop),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            children: [
              SettingsGroup(
                title: l10n('settings.account'),
                children: [
                  ListRow(
                    icon: LucideIcons.user,
                    title: l10n('settings.personal_info'),
                    onTap: () => ctx.nav.push('editProfile'),
                  ),
                  ListRow(
                    icon: LucideIcons.keyRound,
                    title: l10n('settings.change_password'),
                    isLast: true,
                    onTap: () => _openChangePasswordSheet(context, s),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SettingsGroup(
                title: l10n('settings.preferences'),
                children: [
                  ListRow(
                    icon: LucideIcons.languages,
                    title: l10n('settings.language'),
                    subtitle: AppL10n.labelFor(s.localeCode),
                    isLast: true,
                    onTap: () => _openLanguageSheet(context, s),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SettingsGroup(
                title: l10n('settings.notifications'),
                children: [
                  ListRow(
                    icon: LucideIcons.calendarDays,
                    title: l10n('settings.booking_updates'),
                    subtitle: l10n('settings.booking_updates_sub'),
                    right: Toggle(
                      on: st.bookingUpdates,
                      onChanged: (v) =>
                          s.setSettings(st.copyWith(bookingUpdates: v)),
                    ),
                  ),
                  ListRow(
                    icon: LucideIcons.clock,
                    title: l10n('settings.match_reminders'),
                    subtitle: l10n('settings.match_reminders_sub'),
                    right: Toggle(
                      on: st.reminders,
                      onChanged: (v) =>
                          s.setSettings(st.copyWith(reminders: v)),
                    ),
                  ),
                  ListRow(
                    icon: LucideIcons.sparkles,
                    title: l10n('settings.offers_news'),
                    isLast: true,
                    right: Toggle(
                      on: st.promos,
                      onChanged: (v) => s.setSettings(st.copyWith(promos: v)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SettingsGroup(
                title: l10n('settings.privacy'),
                children: [
                  ListRow(
                    icon: LucideIcons.eye,
                    title: l10n('settings.public_profile'),
                    right: Toggle(
                      on: st.publicProfile,
                      onChanged: (v) =>
                          s.setSettings(st.copyWith(publicProfile: v)),
                    ),
                  ),
                  ListRow(
                    icon: LucideIcons.mapPin,
                    title: l10n('settings.precise_location'),
                    isLast: true,
                    right: Toggle(
                      on: st.location,
                      onChanged: (v) async {
                        s.setSettings(st.copyWith(location: v));
                        if (v) {
                          final detected =
                              await LocationService.detectCurrentLocation();
                          if (detected != null && detected.error == null) {
                            await s.setUserLocation(
                              lat: detected.lat,
                              lng: detected.lng,
                              city: detected.city,
                            );
                            s.toast(
                              detected.hasCity
                                  ? 'Location updated: ${detected.city}'
                                  : 'Precise GPS location enabled',
                            );
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SettingsGroup(
                title: l10n('settings.account_mgmt'),
                children: [
                  ListRow(
                    icon: LucideIcons.download,
                    title: l10n('settings.download_data'),
                    onTap: () => _openDataExportSheet(context, s),
                  ),
                  ListRow(
                    icon: LucideIcons.logOut,
                    title: l10n('profile.sign_out'),
                    onTap: () {
                      final clerk = context.read<ClerkAuthService>();
                      showPgDialog(
                        context: context,
                        title: '${l10n('profile.sign_out')}?',
                        body:
                            'You can sign back in anytime with Clerk (email/password or Google).',
                        confirmLabel: l10n('profile.sign_out'),
                        tone: PgButtonVariant.danger,
                        onConfirm: () {
                          unawaited(clerk.signOut().whenComplete(() {
                            s.setFlag(playerAuthed: false);
                          }));
                        },
                      );
                    },
                  ),
                  ListRow(
                    icon: LucideIcons.trash2,
                    title: l10n('settings.delete_account'),
                    danger: true,
                    isLast: true,
                    onTap: () {
                      final clerk = context.read<ClerkAuthService>();
                      showPgDialog(
                        context: context,
                        title: 'Delete your account?',
                        body:
                            'This permanently deletes your account from both Clerk and Supabase and signs you out across devices. This can’t be undone.',
                        confirmLabel: 'Delete',
                        tone: PgButtonVariant.danger,
                        onConfirm: () {
                          unawaited(() async {
                            await s.deleteOwnAccount();
                            await clerk.deleteAccount();
                            s.clearSessionData();
                            s.toast(
                              'Account deleted from Clerk & Supabase',
                              ToastTone.info,
                            );
                          }());
                        },
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openChangePasswordSheet(BuildContext context, AppStore s) {
    final clerk = context.read<ClerkAuthService>();
    final email = s.profile.email.trim();
    var step = 0; // 0 = send code, 1 = confirm code + new password
    var code = '';
    var newPass = '';
    var busy = false;
    String? error;

    showPgSheet(
      context: context,
      title: AppL10n.read(context)('settings.change_password'),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              step == 0
                  ? 'We will send a 6-digit verification code via Clerk to $email so you can set a new password.'
                  : 'Enter the verification code sent to $email and choose your new password (8+ characters).',
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            if (step == 0) ...[
              Field(
                label: 'Account email',
                icon: LucideIcons.mail,
                value: email,
                readOnly: true,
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
                loading: busy,
                icon: LucideIcons.send,
                onPressed: busy || email.isEmpty
                    ? null
                    : () async {
                        setSt(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await clerk.requestPasswordReset(email: email);
                          setSt(() {
                            busy = false;
                            step = 1;
                          });
                          s.toast('Reset code emailed to $email');
                        } catch (e) {
                          setSt(() {
                            busy = false;
                            error =
                                e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: const Text('Send verification code'),
              ),
            ] else ...[
              Field(
                label: 'Verification code',
                icon: LucideIcons.shieldCheck,
                placeholder: '6-digit code from email',
                keyboardType: TextInputType.number,
                value: code,
                onChanged: (v) => setSt(() => code = v),
              ),
              const SizedBox(height: 12),
              Field(
                label: 'New password',
                icon: LucideIcons.lock,
                placeholder: 'At least 8 characters',
                obscureText: true,
                value: newPass,
                onChanged: (v) => setSt(() => newPass = v),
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
                loading: busy,
                icon: LucideIcons.keyRound,
                onPressed: busy || code.trim().length < 4 || newPass.length < 8
                    ? null
                    : () async {
                        setSt(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await clerk.confirmPasswordReset(
                            code: code.trim(),
                            newPassword: newPass,
                            email: email,
                          );
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                          s.toast('Password updated successfully');
                        } catch (e) {
                          setSt(() {
                            busy = false;
                            error =
                                e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: const Text('Update password'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openDataExportSheet(BuildContext context, AppStore s) {
    final json = s.exportMyDataJson();
    Clipboard.setData(ClipboardData(text: json));
    s.toast('Account data JSON copied to clipboard');
    showPgSheet(
      context: context,
      title: AppL10n.read(context)('settings.download_data'),
      builder: (sheetCtx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Your SIR TL3B profile, preferences, bookings, and reviews have been exported as JSON and copied to your clipboard.',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Container(
            constraints: const BoxConstraints(maxHeight: 240),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                json,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  color: AppColors.fg,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          PgButton(
            full: true,
            icon: LucideIcons.copy,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: json));
              s.toast('JSON copied to clipboard');
            },
            child: const Text('Copy JSON export'),
          ),
        ],
      ),
    );
  }
}

void _openLanguageSheet(BuildContext context, AppStore s) {
  const langs = [
    ('en', 'English', 'English · LTR'),
    ('fr', 'Français', 'French · LTR'),
    ('ar', 'العربية', 'Arabic · RTL layout'),
  ];
  final l10n = AppL10n.read(context);
  showPgSheet(
    context: context,
    title: l10n('settings.language'),
    builder: (sheetCtx) => Column(
      children: [
        for (final item in langs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: s.localeCode == item.$1
                  ? AppColors.lime.withValues(alpha: 0.08)
                  : AppColors.ink,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  unawaited(s.setLocale(item.$1));
                },
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: s.localeCode == item.$1
                          ? AppColors.lime
                          : AppColors.line,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$2,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            Text(
                              item.$3,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (s.localeCode == item.$1)
                        const Icon(
                          LucideIcons.circleCheck,
                          size: 20,
                          color: AppColors.lime,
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

void _openHelpSupportSheet(BuildContext context, AppStore s) {
  const supportEmail = 'support@sirtl3b.ma';
  showPgSheet(
    context: context,
    title: AppL10n.read(context)('profile.help'),
    builder: (sheetCtx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PgCard(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick Help',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              SizedBox(height: 8),
              Text(
                '• Arrival check-in: Show your Booking QR + 4-digit PIN at reception.\n'
                '• Voice calls: Available with the venue owner as soon as your booking is confirmed.\n'
                '• No-show disputes: Can be submitted within 7 days from Booking details.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PgButton(
          full: true,
          icon: LucideIcons.mail,
          onPressed: () async {
            final uri = Uri(
              scheme: 'mailto',
              path: supportEmail,
              queryParameters: {
                'subject': 'SIR TL3B Support (${s.profile.email})',
              },
            );
            try {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } catch (_) {
              await Clipboard.setData(const ClipboardData(text: supportEmail));
              s.toast('Support email copied: $supportEmail', ToastTone.info);
            }
          },
          child: const Text('Email support ($supportEmail)'),
        ),
        const SizedBox(height: 8),
        PgButton(
          full: true,
          variant: PgButtonVariant.secondary,
          icon: LucideIcons.copy,
          onPressed: () {
            Clipboard.setData(const ClipboardData(text: supportEmail));
            s.toast('Copied $supportEmail');
          },
          child: const Text('Copy support email'),
        ),
      ],
    ),
  );
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: AppColors.muted,
            ),
          ),
        ),
        PgCard(
          clip: true,
          child: Column(children: children),
        ),
      ],
    );
  }
}
