import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/env/env.dart';
import '../core/theme/tokens.dart';
import '../core/utils/format.dart';
import '../data/models.dart';
import '../data/seed.dart';
import '../state/app_store.dart';
import 'ui_base.dart';
import 'ui_cards.dart';
import 'ui_charts.dart';
import 'ui_inputs.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 1. Real Scannable ISO QR Code (`qr_flutter`) + Player Arrival Pass Card
// ─────────────────────────────────────────────────────────────────────────────

class OpaqueQrCodeView extends StatelessWidget {
  const OpaqueQrCodeView({
    super.key,
    required this.token,
    this.size = 164,
    this.dimmed = false,
  });

  final String token;
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final cleanToken = token.trim().isEmpty ? 'sirtl3b' : token.trim();
    return Opacity(
      opacity: dimmed ? 0.35 : 1,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.lime.withValues(alpha: 0.14),
              blurRadius: 20,
              spreadRadius: 1,
            ),
          ],
        ),
        child: QrImageView(
          data: cleanToken,
          version: QrVersions.auto,
          errorCorrectionLevel: QrErrorCorrectLevel.M,
          padding: EdgeInsets.zero,
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: AppColors.ink,
          ),
          dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class BookingPassCard extends StatefulWidget {
  const BookingPassCard({
    super.key,
    required this.booking,
    this.compact = false,
  });

  final Booking booking;
  final bool compact;

  @override
  State<BookingPassCard> createState() => _BookingPassCardState();
}

class _BookingPassCardState extends State<BookingPassCard> {
  bool _showPin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AppStore>().loadPassForBooking(widget.booking.id);
    });
  }

  @override
  void didUpdateWidget(covariant BookingPassCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.booking.id != widget.booking.id ||
        oldWidget.booking.status != widget.booking.status) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<AppStore>().loadPassForBooking(
              widget.booking.id,
              forceRefresh: widget.booking.status == BookingStatus.confirmed &&
                  oldWidget.booking.status != BookingStatus.confirmed,
            );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final pass = s.passForBooking(widget.booking.id);
    if (pass == null) {
      final isPending = widget.booking.status == BookingStatus.pending;
      final isLoading = s.isPassLoading(widget.booking.id);
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF132419), AppColors.surface],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: (isPending ? AppColors.warn : AppColors.lime)
                .withValues(alpha: 0.28),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: (isPending ? AppColors.warn : AppColors.lime)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    isPending ? LucideIcons.clock : LucideIcons.qrCode,
                    size: 18,
                    color: isPending ? AppColors.warn : AppColors.lime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Arrival QR & PIN Pass',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.fg,
                        ),
                      ),
                      Text(
                        isPending
                            ? 'Waiting for venue confirmation · your live QR & PIN pass will unlock automatically once accepted'
                            : isLoading
                                ? 'Loading your verified QR & PIN pass from server…'
                                : 'Tap below to load your verified QR & PIN pass',
                        style: TextStyle(
                          fontSize: 12,
                          color: isPending ? AppColors.warn : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!isPending) ...[
              const SizedBox(height: 14),
              PgButton(
                size: PgButtonSize.sm,
                variant: PgButtonVariant.secondary,
                loading: isLoading,
                icon: LucideIcons.refreshCw,
                onPressed: isLoading
                    ? null
                    : () => s.loadPassForBooking(
                          widget.booking.id,
                          forceRefresh: true,
                        ),
                child: const Text('Load verified QR & PIN pass'),
              ),
            ],
          ],
        ),
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final locked = pass.isLocked(now);
    final maskedPin = List.filled(pass.pin.length, '•').join(' ');
    final visiblePin = pass.pin.split('').join(' ');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF132419), AppColors.surface],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: locked
              ? AppColors.bad.withValues(alpha: 0.4)
              : AppColors.lime.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.lime.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  LucideIcons.qrCode,
                  size: 18,
                  color: AppColors.lime,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Arrival QR & PIN Pass',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    Text(
                      widget.booking.status == BookingStatus.pending
                          ? 'Pending venue confirmation · ready to scan once confirmed'
                          : 'Opens ${Env.checkinOpenMinutesBefore}m before kick-off · single-use',
                      style: TextStyle(
                        fontSize: 12,
                        color: widget.booking.status == BookingStatus.pending
                            ? AppColors.warn
                            : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(status: locked ? 'locked' : 'qr-verified'),
            ],
          ),
          const SizedBox(height: 18),
          OpaqueQrCodeView(
            token: pass.qrToken,
            size: widget.compact ? 148 : 168,
            dimmed: locked,
          ),
          const SizedBox(height: 12),
          Text(
            'Show this QR OR give your ${pass.pin.length}-digit PIN at reception',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          if (locked) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bad.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.bad.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(LucideIcons.lock, size: 15, color: AppColors.bad),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Locked for 10 min after 5 wrong PIN entries. Staff can verify your ID manually.',
                      style: TextStyle(fontSize: 12, color: AppColors.bad),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.keyRound,
                  size: 16,
                  color: AppColors.lime,
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'CHECK-IN PIN',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.0,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _showPin ? visiblePin : maskedPin,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: AppColors.lime,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() => _showPin = !_showPin),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showPin ? LucideIcons.eyeOff : LucideIcons.eye,
                          size: 13,
                          color: AppColors.fg,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _showPin ? 'Hide' : 'Reveal',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PgButton(
                  size: PgButtonSize.sm,
                  variant: PgButtonVariant.secondary,
                  icon: LucideIcons.copy,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: pass.qrToken));
                    s.toast('Opaque QR token copied for scanner test', ToastTone.info);
                  },
                  child: const Text('Copy token'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PgButton(
                  size: PgButtonSize.sm,
                  variant: PgButtonVariant.outline,
                  icon: LucideIcons.refreshCw,
                  onPressed: locked
                      ? null
                      : () {
                          s.rotateBookingPass(
                            widget.booking.id,
                            actor: Role.player,
                            reason: 'player_rotated',
                          );
                        },
                  child: Text(
                    pass.rotationCount > 0
                        ? 'Rotate (${5 - pass.rotationCount} left)'
                        : 'Rotate pass',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. Staff / Owner QR + PIN Scanner & Verification Sheet
// ─────────────────────────────────────────────────────────────────────────────

Future<void> showQrPinScannerSheet({
  required BuildContext context,
  required Role actor,
  String? preselectedBookingId,
  ValueChanged<String>? onVerifiedBooking,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.raised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
      ),
      child: _QrPinScannerSheetBody(
        actor: actor,
        preselectedBookingId: preselectedBookingId,
        onVerifiedBooking: onVerifiedBooking,
      ),
    ),
  );
}

class _QrPinScannerSheetBody extends StatefulWidget {
  const _QrPinScannerSheetBody({
    required this.actor,
    this.preselectedBookingId,
    this.onVerifiedBooking,
  });

  final Role actor;
  final String? preselectedBookingId;
  final ValueChanged<String>? onVerifiedBooking;

  @override
  State<_QrPinScannerSheetBody> createState() => _QrPinScannerSheetBodyState();
}

class _QrPinScannerSheetBodyState extends State<_QrPinScannerSheetBody> {
  String _qrToken = '';
  String _pin = '';
  bool _verifying = false;
  QrPinVerifyOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    if (widget.preselectedBookingId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final store = context.read<AppStore>();
        if (!store.useMockData) return;
        final pass = store.passForBooking(widget.preselectedBookingId!);
        if (pass != null) {
          setState(() => _qrToken = pass.qrToken);
        }
      });
    }
  }

  Future<void> _submitVerification(AppStore s, {String? scannedToken}) async {
    final tokenToUse = (scannedToken ?? _qrToken).trim();
    final pinToUse = _pin.trim();
    if (_verifying || (tokenToUse.isEmpty && pinToUse.length < 4)) return;

    setState(() {
      if (scannedToken != null) _qrToken = tokenToUse;
      _verifying = true;
      _outcome = null;
    });
    try {
      final res = await s.verifyBookingQrPinLive(
        qrToken: tokenToUse,
        pin: pinToUse,
        bookingId: widget.preselectedBookingId,
        actor: widget.actor,
      );
      if (!mounted) return;
      setState(() => _outcome = res);
      if (res.isVerified && res.booking != null) {
        final bid = res.booking!.id;
        if (context.mounted) Navigator.of(context).pop();
        widget.onVerifiedBooking?.call(bid);
      } else if (res.isVerified) {
        if (context.mounted) Navigator.of(context).pop();
        if (widget.preselectedBookingId != null) {
          widget.onVerifiedBooking?.call(widget.preselectedBookingId!);
        }
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _openCameraScanner(AppStore s) async {
    final scanned = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (_) => const _LiveQrCameraModal(),
    );
    if (!mounted || scanned == null || scanned.trim().isEmpty) return;
    // Automatically check the player in as soon as their real QR code is scanned!
    await _submitVerification(s, scannedToken: scanned.trim());
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final venuePasses = s.activePassesForScanner(currentVenueOnly: true);
    final allPasses = s.activePassesForScanner(currentVenueOnly: false);
    final crossTenantPass = allPasses
        .where((p) => p.tenantId != s.activeTenantId)
        .firstOrNull;

    Booking? previewBooking;
    Pitch? previewPitch;
    BookingVerificationPass? matchedVenuePass;
    for (final p in venuePasses) {
      if (_qrToken.trim().isNotEmpty && p.qrToken == _qrToken.trim()) {
        matchedVenuePass = p;
        previewBooking =
            s.bookings.where((b) => b.id == p.bookingId).firstOrNull;
        break;
      }
    }
    if (previewBooking == null && widget.preselectedBookingId != null) {
      previewBooking = s.bookings
          .where((b) => b.id == widget.preselectedBookingId)
          .firstOrNull;
    }
    if (previewBooking == null && _pin.trim().length >= 4) {
      for (final p in venuePasses) {
        if (p.pin == _pin.trim()) {
          matchedVenuePass = p;
          previewBooking =
              s.bookings.where((b) => b.id == p.bookingId).firstOrNull;
          break;
        }
      }
    }
    if (previewBooking != null) {
      previewPitch = s.maybePitchById(previewBooking.pitchId);
    }

    final hasQr = _qrToken.trim().isNotEmpty;
    final hasPin = _pin.trim().length >= 4;
    final canVerify = !_verifying && (hasQr || hasPin);
    final btnLabel = _verifying
        ? 'Verifying…'
        : hasQr && hasPin
            ? 'Verify QR + PIN & check in'
            : hasQr
                ? 'Verify QR & check in'
                : hasPin
                    ? 'Verify PIN & check in'
                    : 'Scan QR or enter PIN to check in';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.lime.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    LucideIcons.scanLine,
                    size: 20,
                    color: AppColors.lime,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Arrival Check-in (QR or PIN)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.fg,
                        ),
                      ),
                      Text(
                        'Workspace · ${s.activeTenant.name} · Either QR or PIN is enough',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 18, color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Real Camera QR Scanner Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: matchedVenuePass != null
                      ? AppColors.lime.withValues(alpha: 0.45)
                      : AppColors.line,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        matchedVenuePass != null
                            ? LucideIcons.circleCheck
                            : LucideIcons.camera,
                        size: 16,
                        color: matchedVenuePass != null
                            ? AppColors.lime
                            : AppColors.muted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          matchedVenuePass != null
                              ? 'Pass matched · tap below to confirm check-in'
                              : 'Scan the player’s QR code with your camera — OR skip scanning and enter their 4-digit PIN below.',
                          style: TextStyle(
                            fontSize: 12,
                            color: matchedVenuePass != null
                                ? AppColors.lime
                                : AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PgButton(
                    full: true,
                    variant: PgButtonVariant.secondary,
                    icon: LucideIcons.camera,
                    onPressed: _verifying ? null : () => _openCameraScanner(s),
                    child: const Text('Scan QR with camera'),
                  ),
                  if (s.useMockData &&
                      (venuePasses.isNotEmpty || crossTenantPass != null)) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final vp in venuePasses)
                          () {
                            final b = s.bookings
                                .firstWhere((x) => x.id == vp.bookingId);
                            final selected = _qrToken.trim() == vp.qrToken;
                            return PgChip(
                              active: selected,
                              onTap: () => setState(() {
                                _qrToken = vp.qrToken;
                                _outcome = null;
                              }),
                              child: Text(
                                '${b.customer.name} · ${b.time} (PIN ${vp.pin})',
                              ),
                            );
                          }(),
                        if (crossTenantPass != null)
                          PgChip(
                            active: _qrToken.trim() == crossTenantPass.qrToken,
                            onTap: () => setState(() {
                              _qrToken = crossTenantPass.qrToken;
                              _pin = crossTenantPass.pin;
                              _outcome = null;
                            }),
                            child: const Text('Test other-venue QR'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Field(
              label: 'QR token (optional if using PIN)',
              icon: LucideIcons.qrCode,
              placeholder: 'pgqr_...',
              value: _qrToken,
              onChanged: (v) => setState(() {
                _qrToken = v;
                _outcome = null;
              }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(child: Divider(color: AppColors.line)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'OR',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      color: AppColors.muted.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                const Expanded(child: Divider(color: AppColors.line)),
              ],
            ),
            const SizedBox(height: 12),
            Field(
              label: 'Player 4-digit check-in PIN (optional if scanning QR)',
              icon: LucideIcons.keyRound,
              placeholder: 'Enter 4-digit PIN (e.g. 2285)',
              keyboardType: TextInputType.number,
              value: _pin,
              onChanged: (v) => setState(() {
                _pin = v;
                _outcome = null;
              }),
            ),
            if (previewBooking != null && previewPitch != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Avatar(name: previewBooking.customer.name, size: 38),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                previewBooking.customer.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                              Text(
                                '${previewPitch.name} · ${relDay(previewBooking.date)} ${previewBooking.time}–${endTime(previewBooking.time, previewBooking.duration)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(status: previewBooking.status.key),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.warn.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            LucideIcons.userCheck,
                            size: 14,
                            color: AppColors.warn,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Confirm the arriving person matches the booking holder above.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.warn,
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
            if (_outcome != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_outcome!.isVerified ? AppColors.ok : AppColors.bad)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (_outcome!.isVerified ? AppColors.ok : AppColors.bad)
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _outcome!.isVerified
                          ? LucideIcons.circleCheck
                          : LucideIcons.shieldAlert,
                      size: 18,
                      color:
                          _outcome!.isVerified ? AppColors.ok : AppColors.bad,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _outcome!.message,
                        style: TextStyle(
                          fontSize: 13,
                          color: _outcome!.isVerified
                              ? AppColors.ok
                              : AppColors.bad,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            PgButton(
              full: true,
              size: PgButtonSize.lg,
              icon: LucideIcons.shieldCheck,
              loading: _verifying,
              onPressed: canVerify ? () => _submitVerification(s) : null,
              child: Text(btnLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveQrCameraModal extends StatefulWidget {
  const _LiveQrCameraModal();

  @override
  State<_LiveQrCameraModal> createState() => _LiveQrCameraModalState();
}

class _LiveQrCameraModalState extends State<_LiveQrCameraModal> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _captured = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleDetect(BarcodeCapture capture) {
    if (_captured) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        _captured = true;
        if (mounted) Navigator.of(context).pop(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.ink,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 540),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.scanLine,
                    size: 18,
                    color: AppColors.lime,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Scan Player QR Code',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Toggle flashlight',
                    onPressed: () async {
                      try {
                        await _controller.toggleTorch();
                        if (mounted) setState(() => _torchOn = !_torchOn);
                      } catch (_) {}
                    },
                    icon: Icon(
                      _torchOn ? LucideIcons.zap : LucideIcons.zapOff,
                      size: 18,
                      color: _torchOn ? AppColors.lime : AppColors.muted,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close scanner',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: _handleDetect,
                    errorBuilder: (_, error) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.cameraOff,
                              size: 36,
                              color: AppColors.bad,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Camera unavailable',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              error.errorDetails?.message ??
                                  'Allow camera permission in your browser/phone settings, or close this dialog and type the player’s 4-digit PIN instead.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Viewfinder targeting frame
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.lime,
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.lime.withValues(alpha: 0.2),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Text(
                'Point your camera at the player’s SIR TL3B Arrival QR pass. Check-in completes automatically.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. Fair Player Reliability Card (Section 5.5)
// ─────────────────────────────────────────────────────────────────────────────

class PlayerReliabilityCard extends StatelessWidget {
  const PlayerReliabilityCard({
    super.key,
    required this.reliability,
    this.compact = false,
  });

  final PlayerReliability reliability;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final rate = reliability.attendanceRate;
    final pctText = rate != null ? '${rate.round()}%' : '—';
    final minReq = Env.reliabilityMinSample;

    return PgCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.lime.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  LucideIcons.shieldCheck,
                  size: 19,
                  color: AppColors.lime,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Attendance reliability',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    Text(
                      reliability.hasMinimumSample
                          ? '${reliability.tierLabel} · ${reliability.eligibleSampleSize} verified matches'
                          : 'Building sample (${reliability.eligibleSampleSize}/$minReq verified matches)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                pctText,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PgProgress(value: rate ?? 100, height: 7),
          const SizedBox(height: 14),
          Row(
            children: [
              _relCell('Completed', '${reliability.completedGames}', AppColors.ok),
              const SizedBox(width: 8),
              _relCell(
                'No-shows',
                '${reliability.eligibleNoShows}',
                reliability.eligibleNoShows > 0 ? AppColors.warn : AppColors.fg,
              ),
              const SizedBox(width: 8),
              _relCell(
                'Disputed/Excused',
                '${reliability.openDisputedNoShows + reliability.excusedNoShows}',
                const Color(0xFF7DD3FC),
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 12),
            Text(
              'Pending, declined, and venue-cancelled bookings never reduce your score. '
              'Open or accepted no-show disputes are excluded automatically.',
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: AppColors.fg.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _relCell(String label, String val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              val,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. Attendance No-Show Dispute Widgets (Player + Owner/Staff/Admin)
// ─────────────────────────────────────────────────────────────────────────────

Future<void> showOpenDisputeSheet({
  required BuildContext context,
  required Booking booking,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.raised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
      ),
      child: _OpenDisputeSheetBody(booking: booking),
    ),
  );
}

class _OpenDisputeSheetBody extends StatefulWidget {
  const _OpenDisputeSheetBody({required this.booking});
  final Booking booking;

  @override
  State<_OpenDisputeSheetBody> createState() => _OpenDisputeSheetBodyState();
}

class _OpenDisputeSheetBodyState extends State<_OpenDisputeSheetBody> {
  String _reason = '';

  static const List<String> _presets = [
    'Arrived on time — reception desk was unattended',
    'Played the match — QR scanner was offline',
    'Venue gate or pitch was closed on arrival',
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final p = s.pitchById(widget.booking.pitchId);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Dispute no-show record',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${p.name} · ${fmtDate(widget.booking.date)} at ${widget.booking.time}. '
              'While your dispute is open, this booking is excluded from your reliability score.',
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in _presets)
                  PgChip(
                    active: _reason == preset,
                    onTap: () => setState(() => _reason = preset),
                    child: Text(preset),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Field(
              label: 'What happened?',
              placeholder: 'Share arrival time or staff member you spoke with...',
              value: _reason,
              onChanged: (v) => setState(() => _reason = v),
            ),
            const SizedBox(height: 16),
            PgButton(
              full: true,
              size: PgButtonSize.lg,
              icon: LucideIcons.send,
              onPressed: _reason.trim().length < 5
                  ? null
                  : () {
                      final created = s.openAttendanceDispute(
                        bookingId: widget.booking.id,
                        reason: _reason,
                      );
                      if (created != null) {
                        Navigator.of(context).pop();
                      }
                    },
              child: const Text('Submit attendance dispute'),
            ),
          ],
        ),
      ),
    );
  }
}

class PlayerBookingDisputeBanner extends StatelessWidget {
  const PlayerBookingDisputeBanner({
    super.key,
    required this.booking,
  });

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    if (booking.status != BookingStatus.noShow) return const SizedBox.shrink();
    final s = context.watch<AppStore>();
    final dispute = s.disputeForBooking(booking.id);

    if (dispute == null) {
      return PgCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(LucideIcons.shieldQuestionMark, size: 18, color: AppColors.warn),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Were you at the venue?',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.fg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Attendance was not recorded under venue policy. You can open a dispute within ${Env.disputeWindowDays} days — it will be paused from your reliability score during review.',
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 12),
            PgButton(
              size: PgButtonSize.sm,
              variant: PgButtonVariant.outline,
              icon: LucideIcons.flag,
              onPressed: () =>
                  showOpenDisputeSheet(context: context, booking: booking),
              child: const Text('Open no-show dispute'),
            ),
          ],
        ),
      );
    }

    final statusNote = switch (dispute.status) {
      DisputeStatus.open =>
        'Under venue review · excluded from your reliability score while open.',
      DisputeStatus.accepted =>
        'Accepted · this no-show has been excused from your reliability score.',
      DisputeStatus.rejected =>
        'Reviewed and declined by ${dispute.reviewedBy ?? 'venue'}.',
    };

    return PgCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Dispute · ${dispute.code}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const Spacer(),
              StatusBadge(status: dispute.status.badgeKey),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '“${dispute.reason}”',
            style: const TextStyle(fontSize: 13, color: AppColors.fg),
          ),
          const SizedBox(height: 6),
          Text(
            statusNote,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          if (dispute.resolutionNote != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Note: ${dispute.resolutionNote}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class DisputeReviewCard extends StatelessWidget {
  const DisputeReviewCard({
    super.key,
    required this.dispute,
    required this.actor,
    this.canResolve = true,
    this.onOpenBooking,
  });

  final AttendanceDispute dispute;
  final Role actor;
  final bool canResolve;
  final ValueChanged<String>? onOpenBooking;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final b = s.bookings.where((x) => x.id == dispute.bookingId).firstOrNull;
    final p = b != null ? s.maybePitchById(b.pitchId) : null;
    final tenantName = s.tenants
        .where((t) => t.id == dispute.tenantId)
        .firstOrNull
        ?.name;

    return PgCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                dispute.code,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: AppColors.lime,
                ),
              ),
              if (tenantName != null && actor == Role.admin) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '· $tenantName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ),
              ] else
                const Spacer(),
              StatusBadge(status: dispute.status.badgeKey),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: (b != null && onOpenBooking != null)
                ? () => onOpenBooking!(b.id)
                : null,
            child: Row(
              children: [
                Avatar(name: dispute.playerName, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dispute.playerName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.fg,
                        ),
                      ),
                      if (b != null && p != null)
                        Text(
                          '${p.name} · ${relDay(b.date)} ${b.time} · ${fmtDH(b.price)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  timeAgo(dispute.createdAt),
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              dispute.reason,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppColors.fg,
              ),
            ),
          ),
          if (dispute.resolutionNote != null) ...[
            const SizedBox(height: 8),
            Text(
              'Resolution (${dispute.reviewedBy ?? 'Reviewer'}): ${dispute.resolutionNote}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
          if (dispute.status == DisputeStatus.open && canResolve) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: PgButton(
                    full: true,
                    size: PgButtonSize.sm,
                    variant: PgButtonVariant.secondary,
                    icon: LucideIcons.x,
                    onPressed: () => _confirmResolve(
                      context,
                      s,
                      DisputeStatus.rejected,
                    ),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PgButton(
                    full: true,
                    size: PgButtonSize.sm,
                    icon: LucideIcons.circleCheck,
                    onPressed: () => _confirmResolve(
                      context,
                      s,
                      DisputeStatus.accepted,
                    ),
                    child: const Text('Accept & excuse'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _confirmResolve(
    BuildContext context,
    AppStore s,
    DisputeStatus decision,
  ) {
    var note = decision == DisputeStatus.accepted
        ? 'Verified with shift staff — no-show excused.'
        : 'No arrival recorded within grace window.';
    showPgDialog(
      context: context,
      title: decision == DisputeStatus.accepted
          ? 'Accept attendance dispute?'
          : 'Decline attendance dispute?',
      body: decision == DisputeStatus.accepted
          ? '${dispute.playerName} will be notified and this no-show will be removed from their reliability calculation.'
          : '${dispute.playerName} will be notified and the no-show record will remain.',
      confirmLabel:
          decision == DisputeStatus.accepted ? 'Accept dispute' : 'Decline',
      tone: decision == DisputeStatus.accepted
          ? PgButtonVariant.primary
          : PgButtonVariant.danger,
      content: StatefulBuilder(
        builder: (_, setSt) => Field(
          label: 'Resolution note',
          value: note,
          onChanged: (v) {
            note = v;
            setSt(() {});
          },
        ),
      ),
      onConfirm: () => s.resolveAttendanceDispute(
        disputeId: dispute.id,
        decision: decision,
        note: note,
        actor: actor,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 5. Multi-Tenant Workspace Switcher Sheet
// ─────────────────────────────────────────────────────────────────────────────

Future<void> showWorkspaceSwitcherSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.raised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      final s = sheetCtx.watch<AppStore>();
      final workspaces = s.ownerWorkspaces;
      final authorizedWs = s.authorizedWorkspaces;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Spaces & Workspaces',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.fg,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Switch between Player, Tenant (Pitch Owner), and Staff spaces authorized for your account.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              // 1. Player Space (always available to every authenticated user)
              PgCard(
                onTap: () {
                  s.setRole(Role.player);
                  Navigator.of(sheetCtx).pop();
                },
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Avatar(
                      name: s.profile.name,
                      imageUrl: s.profile.avatarUrl,
                      imageBytes: s.localAvatarBytes,
                      size: 42,
                      tone: s.role == Role.player
                          ? AvatarTone.lime
                          : AvatarTone.forest,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Player Space',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            'Discover pitches, book slots & manage your matches',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (s.role == Role.player)
                      const Icon(
                        LucideIcons.circleCheck,
                        size: 20,
                        color: AppColors.lime,
                      ),
                  ],
                ),
              ),
              // 2. Authorized Tenant & Staff Workspaces
              if (authorizedWs.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'YOUR TENANT & STAFF SPACES',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 10),
                for (final ws in authorizedWs) ...[
                  PgCard(
                    onTap: () {
                      s.switchWorkspace(ws.tenantId);
                      s.setRole(ws.isOwner ? Role.owner : Role.staff);
                      Navigator.of(sheetCtx).pop();
                    },
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Avatar(
                              name: ws.tenantName,
                              size: 42,
                              tone: (s.role == Role.owner ||
                                          s.role == Role.staff) &&
                                      ws.tenantId == s.activeTenantId
                                  ? AvatarTone.lime
                                  : AvatarTone.forest,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ws.tenantName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  Text(
                                    '${ws.isOwner ? 'Pitch Owner' : 'Staff (${ws.role})'} · ${planById(ws.planId).name} plan',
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
                            if ((s.role == Role.owner || s.role == Role.staff) &&
                                ws.tenantId == s.activeTenantId)
                              const Icon(
                                LucideIcons.circleCheck,
                                size: 20,
                                color: AppColors.lime,
                              ),
                          ],
                        ),
                        if (ws.isOwner) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: PgButton(
                                  size: PgButtonSize.sm,
                                  variant: s.role == Role.owner &&
                                          ws.tenantId == s.activeTenantId
                                      ? PgButtonVariant.primary
                                      : PgButtonVariant.secondary,
                                  onPressed: () {
                                    s.switchWorkspace(ws.tenantId);
                                    s.setRole(Role.owner);
                                    Navigator.of(sheetCtx).pop();
                                  },
                                  child: const Text('Tenant Space'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: PgButton(
                                  size: PgButtonSize.sm,
                                  variant: s.role == Role.staff &&
                                          ws.tenantId == s.activeTenantId
                                      ? PgButtonVariant.primary
                                      : PgButtonVariant.secondary,
                                  onPressed: () {
                                    s.switchWorkspace(ws.tenantId);
                                    s.setRole(Role.staff);
                                    Navigator.of(sheetCtx).pop();
                                  },
                                  child: const Text('Staff Space'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ] else if (workspaces.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'YOUR TENANT & STAFF SPACES',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < workspaces.length; i++) ...[
                  () {
                    final w = workspaces[i];
                    final active =
                        (s.role == Role.owner || s.role == Role.staff) &&
                            w.id == s.activeTenantId;
                    final pitchCount =
                        s.pitches.where((p) => p.tenantId == w.id).length;
                    return PgCard(
                      onTap: () {
                        s.switchWorkspace(w.id);
                        s.setRole(Role.owner);
                        Navigator.of(sheetCtx).pop();
                      },
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Avatar(
                                name: w.name,
                                size: 42,
                                tone: active
                                    ? AvatarTone.lime
                                    : AvatarTone.forest,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      w.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                    Text(
                                      '${w.city} · ${planById(w.plan).name} plan · $pitchCount pitch${pitchCount == 1 ? '' : 'es'}',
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
                              if (active)
                                const Icon(
                                  LucideIcons.circleCheck,
                                  size: 20,
                                  color: AppColors.lime,
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: PgButton(
                                  size: PgButtonSize.sm,
                                  variant: s.role == Role.owner &&
                                          w.id == s.activeTenantId
                                      ? PgButtonVariant.primary
                                      : PgButtonVariant.secondary,
                                  onPressed: () {
                                    s.switchWorkspace(w.id);
                                    s.setRole(Role.owner);
                                    Navigator.of(sheetCtx).pop();
                                  },
                                  child: const Text('Tenant Space'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: PgButton(
                                  size: PgButtonSize.sm,
                                  variant: s.role == Role.staff &&
                                          w.id == s.activeTenantId
                                      ? PgButtonVariant.primary
                                      : PgButtonVariant.secondary,
                                  onPressed: () {
                                    s.switchWorkspace(w.id);
                                    s.setRole(Role.staff);
                                    Navigator.of(sheetCtx).pop();
                                  },
                                  child: const Text('Staff Space'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }(),
                  if (i < workspaces.length - 1) const SizedBox(height: 10),
                ],
              ],
              // 3. Create Tenant Space / Join Staff Space
              const SizedBox(height: 18),
              const Text(
                'CREATE OR JOIN A SPACE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 10),
              PgCard(
                onTap: () {
                  if (!s.canCreateAnotherTenant) {
                    Navigator.of(sheetCtx).pop();
                    s.toast(
                      'Plan limit reached (${s.ownedTenantCount}/${s.maxOwnedTenants} workspace${s.maxOwnedTenants == 1 ? '' : 's'}). Upgrade to Pro or Business to add another venue.',
                      ToastTone.error,
                    );
                    if (s.canAccessRole(Role.owner)) {
                      s.go(Role.owner, 'more');
                    }
                    return;
                  }
                  Navigator.of(sheetCtx).pop();
                  _showCreateTenantSheet(context);
                },
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: s.canCreateAnotherTenant
                            ? AppColors.lime.withValues(alpha: 0.14)
                            : AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: s.canCreateAnotherTenant
                              ? AppColors.lime.withValues(alpha: 0.3)
                              : AppColors.line,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        s.canCreateAnotherTenant
                            ? LucideIcons.building2
                            : LucideIcons.lock,
                        size: 19,
                        color: s.canCreateAnotherTenant
                            ? AppColors.lime
                            : AppColors.muted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Create Tenant Space',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            s.canCreateAnotherTenant
                                ? (s.ownedTenantCount > 0
                                    ? '${s.ownedTenantCount} of ${s.maxOwnedTenants} workspaces used on your plan'
                                    : 'Register your venue, list pitches & manage bookings')
                                : 'Limit reached (${s.ownedTenantCount}/${s.maxOwnedTenants}) · Upgrade plan to add another',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: s.canCreateAnotherTenant
                                  ? AppColors.muted
                                  : AppColors.warn,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              PgCard(
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  showInvitationAcceptanceSheet(context);
                },
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.line),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        LucideIcons.userCheck,
                        size: 19,
                        color: AppColors.fg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Join Staff Space',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            'Enter a venue invitation code to join as staff',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ],
                ),
              ),
              // 4. Super Admin (ONLY visible when verified in `public.platform_admins`)
              if (s.canAccessRole(Role.admin)) ...[
                const SizedBox(height: 14),
                PgCard(
                  onTap: () {
                    s.setRole(Role.admin);
                    Navigator.of(sheetCtx).pop();
                  },
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: s.role == Role.admin
                              ? AppColors.lime
                              : AppColors.forest,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          LucideIcons.shieldCheck,
                          size: 20,
                          color: s.role == Role.admin
                              ? AppColors.ink
                              : AppColors.lime,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Super Admin',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.fg,
                              ),
                            ),
                            Text(
                              'Verified platform control center',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (s.role == Role.admin)
                        const Icon(
                          LucideIcons.circleCheck,
                          size: 20,
                          color: AppColors.lime,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _showCreateTenantSheet(BuildContext context) {
  String name = '';
  String slug = '';
  bool slugEditedManually = false;
  bool submitting = false;
  String? error;

  String toSlug(String raw) => raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'-{2,}'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.raised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> submit() async {
            if (submitting) return;
            setState(() {
              submitting = true;
              error = null;
            });
            try {
              await ctx.read<AppStore>().createTenantWorkspace(
                    name: name,
                    slug: slug,
                  );
              if (ctx.mounted) Navigator.of(ctx).pop();
            } catch (e) {
              if (ctx.mounted) {
                setState(() {
                  error = e.toString().replaceFirst('Exception: ', '');
                  submitting = false;
                });
              }
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Create Tenant Space',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Set up your football venue workspace to publish pitches, manage bookings, and invite staff.',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                    const SizedBox(height: 16),
                    Field(
                      label: 'Venue / Workspace name',
                      value: name,
                      placeholder: 'e.g. Atlas Arena Casablanca',
                      icon: LucideIcons.building2,
                      onChanged: (v) {
                        setState(() {
                          name = v;
                          if (!slugEditedManually) {
                            slug = toSlug(v);
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Field(
                      label: 'Workspace URL slug',
                      value: slug,
                      placeholder: 'atlas-arena-casablanca',
                      icon: LucideIcons.link,
                      onChanged: (v) {
                        setState(() {
                          slugEditedManually = true;
                          slug = v;
                        });
                      },
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.bad,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    PgButton(
                      full: true,
                      onPressed: submitting ? null : submit,
                      child: Text(
                        submitting
                            ? 'Creating workspace…'
                            : 'Create Tenant Space',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Extracts a raw invitation token from either a plain code or any universal URL:
/// - `https://sirt3lb.app/invite/TOKEN`
/// - `https://app.sirt3lb.app/?invite=TOKEN`
/// - `http://localhost:55721/invite/TOKEN` or `?token=TOKEN`
/// - `io.sirtl3b.app://invite/TOKEN` or `io.sirtl3b.app://invite?token=TOKEN`
String extractInvitationToken(String rawInput) {
  final trimmed = rawInput.trim();
  if (trimmed.isEmpty) return '';
  final uri = Uri.tryParse(trimmed);
  if (uri != null &&
      (uri.hasScheme ||
          trimmed.contains('/invite/') ||
          trimmed.contains('token=') ||
          trimmed.contains('invite='))) {
    final qp = uri.queryParameters['token'] ?? uri.queryParameters['invite'];
    if (qp != null && qp.trim().isNotEmpty) return qp.trim();

    // Custom scheme: io.sirtl3b.app://invite/TOKEN
    if (uri.host == 'invite' && uri.pathSegments.isNotEmpty) {
      final seg = uri.pathSegments.first.trim();
      if (seg.isNotEmpty) return seg;
    }

    // Path-based universal URL: https://sirtl3b.app/invite/TOKEN
    final segs = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
    final idx = segs.indexOf('invite');
    if (idx != -1 && idx + 1 < segs.length) {
      return segs[idx + 1].trim();
    }
  }
  return trimmed;
}

String _friendlyDbPermLabel(String dbPerm) => switch (dbPerm) {
      'view_bookings' => 'View schedule & bookings',
      'manage_bookings' => 'Accept or reject booking requests',
      'create_walkin_bookings' => 'Register walk-in bookings',
      'record_attendance' => 'QR / PIN check-in & attendance',
      'view_reports' => 'View revenue & analytics',
      'manage_payments' => 'Record cash payments',
      'manage_closures' => 'Facility maintenance & closures',
      'manage_pitches' => 'Manage pitch details',
      'respond_to_reviews' => 'Respond to player reviews',
      _ => dbPerm.replaceAll('_', ' '),
    };

/// Cross-platform invitation review & explicit acceptance sheet.
/// Resolves the token via `preview_tenant_invitation`, shows tenant name, role,
/// default permissions, and verified email match before requiring explicit acceptance.
Future<void> showInvitationAcceptanceSheet(
  BuildContext context, {
  String? initialToken,
}) {
  String tokenInput = extractInvitationToken(initialToken ?? '');
  InvitationPreview? preview;
  bool loadingPreview = false;
  bool accepting = false;
  bool autoLoaded = false;
  String? error;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.raised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> resolvePreview() async {
            final clean = extractInvitationToken(tokenInput);
            if (clean.isEmpty) {
              setState(() => error = 'Paste an invitation code or link.');
              return;
            }
            setState(() {
              tokenInput = clean;
              loadingPreview = true;
              error = null;
              preview = null;
            });
            try {
              final res =
                  await ctx.read<AppStore>().previewStaffInvitation(clean);
              if (ctx.mounted) {
                setState(() {
                  preview = res;
                  loadingPreview = false;
                });
              }
            } catch (e) {
              if (ctx.mounted) {
                setState(() {
                  error = e.toString().replaceFirst('Exception: ', '');
                  loadingPreview = false;
                });
              }
            }
          }

          Future<void> accept() async {
            if (accepting) return;
            setState(() {
              accepting = true;
              error = null;
            });
            try {
              final store = ctx.read<AppStore>();
              await store.acceptStaffInvitation(tokenInput);
              store.setPendingInviteToken(null);
              if (ctx.mounted) Navigator.of(ctx).pop();
            } catch (e) {
              if (ctx.mounted) {
                setState(() {
                  error = e.toString().replaceFirst('Exception: ', '');
                  accepting = false;
                });
              }
            }
          }

          if (!autoLoaded && tokenInput.isNotEmpty) {
            autoLoaded = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (ctx.mounted) resolvePreview();
            });
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Join Staff Space',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Paste the universal invitation link or code from your venue owner to review role & permissions before accepting.',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                    const SizedBox(height: 16),
                    Field(
                      label: 'Invitation link or code',
                      value: tokenInput,
                      placeholder: 'Paste link or code',
                      icon: LucideIcons.keyRound,
                      onChanged: (v) => setState(() {
                        tokenInput = v;
                        preview = null;
                        error = null;
                      }),
                    ),
                    if (preview == null) ...[
                      const SizedBox(height: 14),
                      PgButton(
                        full: true,
                        loading: loadingPreview,
                        onPressed: loadingPreview ? null : resolvePreview,
                        child: Text(
                          loadingPreview
                              ? 'Checking invitation…'
                              : 'Review Invitation',
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 14),
                      if (!preview!.isValid)
                        PgCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.circleAlert,
                                size: 18,
                                color: AppColors.bad,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  switch (preview!.status) {
                                    'expired' =>
                                      'This invitation has expired. Ask the venue owner to send a new invitation.',
                                    'revoked' =>
                                      'This invitation was revoked by the venue owner.',
                                    'accepted' =>
                                      'This single-use invitation has already been accepted.',
                                    _ =>
                                      'Invitation not found or invalid. Check the code and try again.',
                                  },
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.fg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        PgCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Avatar(
                                    name: preview!.tenantName,
                                    size: 40,
                                    tone: AvatarTone.lime,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          preview!.tenantName,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.fg,
                                          ),
                                        ),
                                        Text(
                                          'Role: ${preview!.role.label} · Invited: ${preview!.invitedEmailMasked}',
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
                              if (preview!.defaultPermissions.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                const Text(
                                  'Included permissions:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.fg,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (final p in preview!.defaultPermissions)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: Text(
                                      '• ${_friendlyDbPermLabel(p)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (!preview!.emailMatchesCurrentUser)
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
                                Expanded(
                                  child: Text(
                                    'Your signed-in verified email does not match ${preview!.invitedEmailMasked}. Sign in with the invited email to accept.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),
                        PgButton(
                          full: true,
                          loading: accepting,
                          onPressed:
                              (accepting || !preview!.emailMatchesCurrentUser)
                                  ? null
                                  : accept,
                          child: Text(
                            accepting
                                ? 'Accepting invitation…'
                                : 'Accept & Join Staff Space',
                          ),
                        ),
                      ],
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.bad,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
