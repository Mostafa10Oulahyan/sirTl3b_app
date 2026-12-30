import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../state/app_store.dart';
import 'ui.dart';

/// Opens the stadium-night WebRTC voice call modal for the currently active call.
Future<void> showVoiceCallSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: AppColors.ink,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) => const _VoiceCallModal(),
  );
}

class _VoiceCallModal extends StatefulWidget {
  const _VoiceCallModal();

  @override
  State<_VoiceCallModal> createState() => _VoiceCallModalState();
}

class _VoiceCallModalState extends State<_VoiceCallModal> {
  Timer? _tick;
  bool _speaker = true;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _formatDuration(DateTime? since) {
    if (since == null) return '00:00';
    final d = DateTime.now().difference(since);
    final m = d.inMinutes.clamp(0, 99).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).clamp(0, 59).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatCurrentClock() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final call = store.activeCall;

    if (call == null && !_popped) {
      _popped = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return const SizedBox(height: 120);
    }
    if (call == null) return const SizedBox(height: 120);

    final nowClock = _formatCurrentClock();
    final statusLabel = switch (call.status) {
      BookingCallStatus.ringing => call.isIncoming
          ? 'Incoming voice call · $nowClock'
          : 'Calling… · $nowClock',
      BookingCallStatus.accepted =>
        'Connected · ${_formatDuration(call.answeredAt ?? call.startedAt)}',
      BookingCallStatus.rejected => 'Call declined',
      BookingCallStatus.missed => 'No answer',
      BookingCallStatus.cancelledByBooking => 'Ended · Booking cancelled',
      BookingCallStatus.ended => 'Call ended',
    };

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF142419), AppColors.ink],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.lime.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.lime.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.lock,
                    size: 12,
                    color: AppColors.lime,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Match · ${call.pitchName} (${call.bookingLabel})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lime,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.lime.withValues(
                    alpha: call.status == BookingCallStatus.accepted ? 0.55 : 0.25,
                  ),
                  width: 2,
                ),
              ),
              child: Avatar(
                name: call.peerName,
                size: 84,
                tone: AvatarTone.lime,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              call.peerName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.fg,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              statusLabel,
              style: TextStyle(
                fontSize: 14,
                color: call.status == BookingCallStatus.accepted
                    ? AppColors.lime
                    : AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 32),
            if (call.isIncoming && call.status == BookingCallStatus.ringing)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _circleAction(
                    icon: LucideIcons.phoneOff,
                    label: 'Decline',
                    bg: AppColors.bad,
                    fg: AppColors.fg,
                    onTap: () => unawaited(store.rejectIncomingCall()),
                  ),
                  _circleAction(
                    icon: LucideIcons.phoneCall,
                    label: 'Accept',
                    bg: AppColors.lime,
                    fg: AppColors.ink,
                    onTap: () => unawaited(store.acceptIncomingCall()),
                  ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _circleAction(
                    icon: call.muted ? LucideIcons.micOff : LucideIcons.mic,
                    label: call.muted ? 'Unmute' : 'Mute',
                    bg: call.muted ? AppColors.fg : AppColors.surface,
                    fg: call.muted ? AppColors.ink : AppColors.fg,
                    onTap: store.toggleCallMute,
                  ),
                  _circleAction(
                    icon: LucideIcons.phoneOff,
                    label: 'End call',
                    bg: AppColors.bad,
                    fg: AppColors.fg,
                    size: 64,
                    onTap: () => unawaited(store.endActiveCall()),
                  ),
                  _circleAction(
                    icon: _speaker
                        ? LucideIcons.volume2
                        : LucideIcons.volume1,
                    label: _speaker ? 'Speaker' : 'Earpiece',
                    bg: _speaker ? AppColors.raised : AppColors.surface,
                    fg: _speaker ? AppColors.lime : AppColors.fg,
                    onTap: () {
                      final next = !_speaker;
                      setState(() => _speaker = next);
                      unawaited(store.setCallSpeaker(next));
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _circleAction({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
    double size = 56,
  }) {
    return Column(
      children: [
        Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, size: 22, color: fg),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    );
  }
}
