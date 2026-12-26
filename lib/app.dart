import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/env/env.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/tokens.dart';
import 'data/models.dart';
import 'features/admin/admin_app.dart';
import 'features/owner/owner_app.dart';
import 'features/player/player_app.dart';
import 'features/staff/staff_app.dart';
import 'state/app_store.dart';
import 'widgets/ui.dart';

class PlaygroundApp extends StatelessWidget {
  const PlaygroundApp({super.key});

  @override
  Widget build(BuildContext context) {
    final localeCode = context.select<AppStore, String>((s) => s.localeCode);
    final isRtl = localeCode == 'ar';
    return MaterialApp(
      title: Env.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      builder: (context, child) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AppShell(),
    );
  }
}

/// Root production application shell.
///
/// Renders ONLY the currently authorized experience (`Player`, `Pitch Owner`,
/// `Staff`, or server-verified `Super Admin`). Development role bars and the
/// internal Design System showcase are intentionally excluded from production.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String? _promptedInviteToken;
  String? _promptedIncomingCallId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (kIsWeb) {
        final token = extractInvitationToken(Uri.base.toString());
        if (token.isNotEmpty && token != Uri.base.toString()) {
          context.read<AppStore>().setPendingInviteToken(token);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();

    // Auto-open universal invitation review sheet once authenticated.
    final pendingToken = s.pendingInviteToken;
    if (pendingToken != null &&
        pendingToken.isNotEmpty &&
        s.flags.playerAuthed &&
        _promptedInviteToken != pendingToken) {
      _promptedInviteToken = pendingToken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showInvitationAcceptanceSheet(context, initialToken: pendingToken);
      });
    }

    // Auto-open incoming WebRTC voice call sheet as soon as a call rings.
    final activeCall = s.activeCall;
    if (activeCall != null &&
        activeCall.isIncoming &&
        activeCall.status == BookingCallStatus.ringing &&
        _promptedIncomingCallId != activeCall.id) {
      _promptedIncomingCallId = activeCall.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showVoiceCallSheet(context);
      });
    } else if (activeCall == null && _promptedIncomingCallId != null) {
      _promptedIncomingCallId = null;
    }

    // Enforce server-verified role authorization on every build.
    final effectiveRole = s.canAccessRole(s.role) ? s.role : Role.player;

    if (effectiveRole == Role.admin) {
      return const Stack(
        children: [
          AdminApp(),
          Toaster(),
        ],
      );
    }

    final Widget app = switch (effectiveRole) {
      Role.player => const PlayerApp(),
      Role.owner => const OwnerApp(),
      Role.staff => const StaffApp(),
      Role.admin => const AdminApp(),
    };

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            app,
            const Toaster(),
          ],
        ),
      ),
    );
  }
}
