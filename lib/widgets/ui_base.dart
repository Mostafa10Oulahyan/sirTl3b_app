import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/tokens.dart';
import '../core/utils/format.dart';
import '../data/models.dart';
import '../data/seed.dart';
import '../state/app_store.dart';

const Map<String, IconData> facilityIcon = {
  'Floodlights': LucideIcons.lightbulb,
  'Parking': LucideIcons.car,
  'Changing rooms': LucideIcons.shirt,
  'Showers': LucideIcons.showerHead,
  'Café': LucideIcons.coffee,
  'Wi-Fi': LucideIcons.wifi,
  'Bibs & balls': LucideIcons.volleyball,
  'Covered': LucideIcons.umbrella,
};

String directionsUrl(Pitch p) =>
    'https://www.openstreetmap.org/directions?to=${p.resolvedLat.toStringAsFixed(6)},${p.resolvedLng.toStringAsFixed(6)}#map=15/${p.resolvedLat.toStringAsFixed(6)}/${p.resolvedLng.toStringAsFixed(6)}';

Future<void> openDirections(Pitch p, AppStore store) async {
  final url = directionsUrl(p);
  await Clipboard.setData(ClipboardData(text: url));
  try {
    final launched = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (launched) {
      store.toast('Opened directions to ${p.name}', ToastTone.info);
      return;
    }
  } catch (_) {}
  store.toast('Maps link copied to clipboard', ToastTone.info);
}

void downloadIcs(Booking b, Pitch p, AppStore store) {
  String dt(String date, String time) =>
      '${date.replaceAll('-', '')}T${time.replaceAll(':', '')}00';
  final ics = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//SIR TL3B//EN',
    'BEGIN:VEVENT',
    'UID:${b.code}@sirtl3b.ma',
    'SUMMARY:Football at ${p.name}',
    'DTSTART:${dt(b.date, b.time)}',
    'DTEND:${dt(b.date, endTime(b.time, b.duration))}',
    'LOCATION:${p.address}, ${p.city}',
    'DESCRIPTION:SIR TL3B booking ${b.code} · Pay ${b.price} DH at venue',
    'END:VEVENT',
    'END:VCALENDAR',
  ].join('\r\n');
  Clipboard.setData(ClipboardData(text: ics));
  store.toast('Calendar invite (${b.code}) copied to clipboard', ToastTone.info);
}

enum ScreenAnimation { screenIn, pushIn, none }

class Screen extends StatefulWidget {
  const Screen({
    super.key,
    required this.children,
    this.footer,
    this.animate = ScreenAnimation.screenIn,
    this.padding = EdgeInsets.zero,
    this.scrollController,
    this.scrollable = true,
  });

  final List<Widget> children;
  final Widget? footer;
  final ScreenAnimation animate;
  final EdgeInsetsGeometry padding;
  final ScrollController? scrollController;
  final bool scrollable;

  @override
  State<Screen> createState() => _ScreenState();
}

class _ScreenState extends State<Screen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    final dur = widget.animate == ScreenAnimation.pushIn
        ? const Duration(milliseconds: 300)
        : widget.animate == ScreenAnimation.screenIn
            ? const Duration(milliseconds: 320)
            : Duration.zero;
    _ctrl = AnimationController(vsync: this, duration: dur);
    final curve = CurvedAnimation(
      parent: _ctrl,
      curve: const Cubic(0.2, 0.8, 0.2, 1.0),
    );
    _opacity = Tween<double>(begin: 0, end: 1).animate(curve);
    _slide = Tween<Offset>(
      begin: widget.animate == ScreenAnimation.pushIn
          ? const Offset(0.06, 0)
          : widget.animate == ScreenAnimation.screenIn
              ? const Offset(0, 0.02)
              : Offset.zero,
      end: Offset.zero,
    ).animate(curve);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = widget.scrollable
        ? SingleChildScrollView(
            controller: widget.scrollController,
            padding: widget.padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.children,
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.children,
          );

    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: ColoredBox(
          color: AppColors.ink,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: body),
              if (widget.footer != null) widget.footer!,
            ],
          ),
        ),
      ),
    );
  }
}

class Footer extends StatelessWidget {
  const Footer({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.95),
        border: const Border(top: BorderSide(color: AppColors.line)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottom > 0 ? bottom + 8 : 20),
      child: child,
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final IconData? icon;
  final Widget label;
  final Widget value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: DefaultTextStyle(
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: AppColors.muted),
                    const SizedBox(width: 10),
                  ],
                  Flexible(child: label),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: DefaultTextStyle(
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.fg,
              ),
              child: value,
            ),
          ),
        ],
      ),
    );
  }
}

class Timeline extends StatelessWidget {
  const Timeline({super.key, required this.items});
  final List<TimelineEntry> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < items.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 18,
                  child: Column(
                    children: [
                      const SizedBox(height: 4),
                      Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == items.length - 1
                              ? AppColors.lime.withValues(alpha: 0.3)
                              : AppColors.forest,
                          border: Border.all(
                            width: 2,
                            color: i == items.length - 1
                                ? AppColors.lime
                                : AppColors.forest,
                          ),
                        ),
                      ),
                      if (i < items.length - 1)
                        Expanded(
                          child: Container(
                            width: 1,
                            color: AppColors.line,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < items.length - 1 ? 20 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].label,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.fg,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeAgo(items[i].at),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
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

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 28, this.word = true});
  final double size;
  final bool word;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.24),
          child: Image.asset(
            AppImages.officialLogo,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        if (word) ...[
          const SizedBox(width: 10),
          RichText(
            text: const TextSpan(
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.9,
              ),
              children: [
                TextSpan(
                  text: 'SIR ',
                  style: TextStyle(color: AppColors.fg),
                ),
                TextSpan(
                  text: 'TL3B',
                  style: TextStyle(color: AppColors.lime),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class SecondaryLogo extends StatelessWidget {
  const SecondaryLogo({super.key, this.height = 148});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppImages.secondaryLogo,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
}

enum PgButtonVariant { primary, secondary, outline, ghost, danger }

enum PgButtonSize { sm, md, lg }

class PgButton extends StatelessWidget {
  const PgButton({
    super.key,
    required this.child,
    this.onPressed,
    this.variant = PgButtonVariant.primary,
    this.size = PgButtonSize.md,
    this.full = false,
    this.icon,
    this.iconRight,
    this.loading = false,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final PgButtonVariant variant;
  final PgButtonSize size;
  final bool full;
  final IconData? icon;
  final IconData? iconRight;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;
    final height = switch (size) {
      PgButtonSize.sm => 36.0,
      PgButtonSize.md => 44.0,
      PgButtonSize.lg => 52.0,
    };
    final hPad = switch (size) {
      PgButtonSize.sm => 14.0,
      PgButtonSize.md => 16.0,
      PgButtonSize.lg => 20.0,
    };
    final fontSize = switch (size) {
      PgButtonSize.sm => 13.0,
      PgButtonSize.md => 14.0,
      PgButtonSize.lg => 15.0,
    };
    final gap = size == PgButtonSize.sm ? 6.0 : 8.0;
    final iconSize = size == PgButtonSize.sm ? 15.0 : 18.0;

    final Color bg;
    final Color fg;
    final BorderSide? border;
    final List<BoxShadow>? shadows;

    switch (variant) {
      case PgButtonVariant.primary:
        bg = AppColors.lime;
        fg = AppColors.ink;
        border = null;
        shadows = disabled
            ? null
            : [
                BoxShadow(
                  color: AppColors.lime.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ];
      case PgButtonVariant.secondary:
        bg = AppColors.raised;
        fg = AppColors.fg;
        border = const BorderSide(color: AppColors.line);
        shadows = null;
      case PgButtonVariant.outline:
        bg = Colors.transparent;
        fg = AppColors.fg;
        border = const BorderSide(color: AppColors.line);
        shadows = null;
      case PgButtonVariant.ghost:
        bg = Colors.transparent;
        fg = AppColors.fg;
        border = null;
        shadows = null;
      case PgButtonVariant.danger:
        bg = AppColors.bad.withValues(alpha: 0.1);
        fg = AppColors.bad;
        border = BorderSide(color: AppColors.bad.withValues(alpha: 0.25));
        shadows = null;
    }

    final btn = Opacity(
      opacity: disabled ? 0.4 : 1.0,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: hPad),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: border == null ? null : Border.fromBorderSide(border),
              boxShadow: shadows,
            ),
            child: Row(
              mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading) ...[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  ),
                  SizedBox(width: gap),
                ] else if (icon != null) ...[
                  Icon(icon, size: iconSize, color: fg),
                  SizedBox(width: gap),
                ],
                Flexible(
                  child: DefaultTextStyle(
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    child: child,
                  ),
                ),
                if (iconRight != null && !loading) ...[
                  SizedBox(width: gap),
                  Icon(iconRight, size: iconSize, color: fg),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return full ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class PgIconButton extends StatelessWidget {
  const PgIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    required this.label,
    this.badge,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String label;
  final int? badge;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final showBadge = badge != null && badge! > 0;
    return Semantics(
      label: label,
      button: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.raised.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 19,
                color: active ? AppColors.lime : AppColors.fg,
              ),
            ),
          ),
          if (showBadge)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.label});

  final String status;
  final String? label;

  static ({String label, Color bg, Color fg, Color border}) _resolve(String s) {
    final key = s == 'pending-review' ? 'review' : s;
    return switch (key) {
      'pending' => (
          label: 'Pending',
          bg: AppColors.warn.withValues(alpha: 0.12),
          fg: AppColors.warn,
          border: AppColors.warn.withValues(alpha: 0.25),
        ),
      'confirmed' => (
          label: 'Confirmed',
          bg: AppColors.lime.withValues(alpha: 0.12),
          fg: AppColors.lime,
          border: AppColors.lime.withValues(alpha: 0.25),
        ),
      'checked-in' => (
          label: 'Checked in',
          bg: AppColors.sky.withValues(alpha: 0.12),
          fg: const Color(0xFF7DD3FC),
          border: AppColors.sky.withValues(alpha: 0.25),
        ),
      'completed' => (
          label: 'Completed',
          bg: AppColors.ok.withValues(alpha: 0.12),
          fg: AppColors.ok,
          border: AppColors.ok.withValues(alpha: 0.25),
        ),
      'cancelled' => (
          label: 'Cancelled',
          bg: Colors.white.withValues(alpha: 0.05),
          fg: AppColors.muted,
          border: Colors.white.withValues(alpha: 0.10),
        ),
      'rejected' => (
          label: 'Declined',
          bg: AppColors.bad.withValues(alpha: 0.12),
          fg: AppColors.bad,
          border: AppColors.bad.withValues(alpha: 0.25),
        ),
      'no-show' => (
          label: 'No-show',
          bg: AppColors.bad.withValues(alpha: 0.12),
          fg: AppColors.bad,
          border: AppColors.bad.withValues(alpha: 0.25),
        ),
      'expired' => (
          label: 'Expired',
          bg: Colors.white.withValues(alpha: 0.06),
          fg: AppColors.muted,
          border: AppColors.warn.withValues(alpha: 0.25),
        ),
      'published' => (
          label: 'Live',
          bg: AppColors.lime.withValues(alpha: 0.12),
          fg: AppColors.lime,
          border: AppColors.lime.withValues(alpha: 0.25),
        ),
      'active' => (
          label: 'Active',
          bg: AppColors.ok.withValues(alpha: 0.12),
          fg: AppColors.ok,
          border: AppColors.ok.withValues(alpha: 0.25),
        ),
      'trial' => (
          label: 'Trial',
          bg: AppColors.sky.withValues(alpha: 0.12),
          fg: const Color(0xFF7DD3FC),
          border: AppColors.sky.withValues(alpha: 0.25),
        ),
      'suspended' => (
          label: 'Suspended',
          bg: AppColors.bad.withValues(alpha: 0.12),
          fg: AppColors.bad,
          border: AppColors.bad.withValues(alpha: 0.25),
        ),
      'inactive' => (
          label: 'Inactive',
          bg: Colors.white.withValues(alpha: 0.05),
          fg: AppColors.muted,
          border: Colors.white.withValues(alpha: 0.10),
        ),
      'invited' => (
          label: 'Invited',
          bg: AppColors.warn.withValues(alpha: 0.12),
          fg: AppColors.warn,
          border: AppColors.warn.withValues(alpha: 0.25),
        ),
      'paid' => (
          label: 'Paid',
          bg: AppColors.ok.withValues(alpha: 0.12),
          fg: AppColors.ok,
          border: AppColors.ok.withValues(alpha: 0.25),
        ),
      'open' => (
          label: 'Open',
          bg: AppColors.warn.withValues(alpha: 0.12),
          fg: AppColors.warn,
          border: AppColors.warn.withValues(alpha: 0.25),
        ),
      'accepted' => (
          label: 'Accepted',
          bg: AppColors.ok.withValues(alpha: 0.12),
          fg: AppColors.ok,
          border: AppColors.ok.withValues(alpha: 0.25),
        ),
      'dispute-rejected' => (
          label: 'Rejected',
          bg: AppColors.bad.withValues(alpha: 0.12),
          fg: AppColors.bad,
          border: AppColors.bad.withValues(alpha: 0.25),
        ),
      'locked' => (
          label: 'Locked',
          bg: AppColors.bad.withValues(alpha: 0.12),
          fg: AppColors.bad,
          border: AppColors.bad.withValues(alpha: 0.25),
        ),
      'qr-verified' => (
          label: 'QR + PIN',
          bg: AppColors.lime.withValues(alpha: 0.12),
          fg: AppColors.lime,
          border: AppColors.lime.withValues(alpha: 0.25),
        ),
      'manual-override' => (
          label: 'Manual desk',
          bg: Colors.white.withValues(alpha: 0.06),
          fg: AppColors.muted,
          border: Colors.white.withValues(alpha: 0.12),
        ),
      'resolved' => (
          label: 'Resolved',
          bg: AppColors.ok.withValues(alpha: 0.12),
          fg: AppColors.ok,
          border: AppColors.ok.withValues(alpha: 0.25),
        ),
      'review' => (
          label: 'In review',
          bg: AppColors.warn.withValues(alpha: 0.12),
          fg: AppColors.warn,
          border: AppColors.warn.withValues(alpha: 0.25),
        ),
      _ => (
          label: 'Draft',
          bg: Colors.white.withValues(alpha: 0.05),
          fg: AppColors.muted,
          border: Colors.white.withValues(alpha: 0.10),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = _resolve(status);
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: s.bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: s.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: s.fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label ?? s.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: s.fg,
            ),
          ),
        ],
      ),
    );
  }
}

enum TagTone { normal, lime, dark }

class Tag extends StatelessWidget {
  const Tag({super.key, required this.child, this.tone = TagTone.normal});

  final Widget child;
  final TagTone tone;

  @override
  Widget build(BuildContext context) {
    final bg = switch (tone) {
      TagTone.lime => AppColors.lime,
      TagTone.dark => AppColors.ink.withValues(alpha: 0.78),
      TagTone.normal => Colors.white.withValues(alpha: 0.06),
    };
    final fg = switch (tone) {
      TagTone.lime => AppColors.ink,
      TagTone.dark => AppColors.fg,
      TagTone.normal => AppColors.fg.withValues(alpha: 0.85),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          DefaultTextStyle(
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

class PitchPhoto extends StatelessWidget {
  const PitchPhoto({
    super.key,
    this.source,
    this.bytes,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  final String? source;
  final Uint8List? bytes;
  final double? width;
  final double? height;
  final BoxFit fit;

  Widget _fallback() {
    return Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.forest, AppColors.ink],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.sports_soccer_rounded,
        size: 28,
        color: AppColors.lime.withValues(alpha: 0.45),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (bytes != null && bytes!.isNotEmpty) {
      return Image.memory(
        bytes!,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    final src = source?.trim() ?? '';
    if (src.isEmpty) return _fallback();
    if (src.startsWith('http://') || src.startsWith('https://')) {
      return Image.network(
        src,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: width,
            height: height,
            color: AppColors.surface,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.lime,
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    return Image.asset(
      src,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => _fallback(),
    );
  }
}

class Rating extends StatelessWidget {
  const Rating({
    super.key,
    required this.value,
    this.count,
    this.large = false,
  });

  final double value;
  final int? count;
  final bool large;

  @override
  Widget build(BuildContext context) {
    if (value <= 0) {
      return const Text(
        'New',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.muted,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_rounded,
          size: large ? 17 : 15,
          color: AppColors.lime,
        ),
        const SizedBox(width: 3),
        Text(
          value.toStringAsFixed(1),
          style: TextStyle(
            fontSize: large ? 14 : 13,
            fontWeight: FontWeight.w600,
            color: AppColors.fg,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 3),
          Text(
            '($count)',
            style: TextStyle(
              fontSize: large ? 14 : 13,
              fontWeight: FontWeight.w400,
              color: AppColors.muted,
            ),
          ),
        ],
      ],
    );
  }
}

class StarInput extends StatelessWidget {
  const StarInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 32,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 1; i <= 5; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(
                i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color: i <= value
                    ? AppColors.lime
                    : Colors.white.withValues(alpha: 0.2),
              ),
            ),
          ),
      ],
    );
  }
}

enum AvatarTone { forest, lime }

class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.name,
    this.size = 40,
    this.tone = AvatarTone.forest,
    this.imageUrl,
    this.imageBytes,
  });

  final String name;
  final double size;
  final AvatarTone tone;
  final String? imageUrl;
  final Uint8List? imageBytes;

  Widget _initialsFallback() => Center(
        child: Text(
          initials(name),
          style: TextStyle(
            fontSize: size * 0.34,
            fontWeight: FontWeight.w600,
            color: tone == AvatarTone.lime ? AppColors.ink : AppColors.lime,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hasBytes = imageBytes != null && imageBytes!.isNotEmpty;
    final cleanUrl = imageUrl?.trim() ?? '';
    final hasUrl = cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://');

    Widget content = _initialsFallback();
    if (hasBytes) {
      content = Image.memory(
        imageBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _initialsFallback(),
      );
    } else if (hasUrl) {
      content = Image.network(
        cleanUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _initialsFallback(),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tone == AvatarTone.lime ? AppColors.lime : AppColors.forest,
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    this.title,
    this.subtitle,
    this.onBack,
    this.right,
    this.transparent = false,
    this.large = false,
  });

  final Widget? title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? right;
  final bool transparent;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: transparent
          ? null
          : BoxDecoration(
              color: AppColors.ink.withValues(alpha: 0.9),
              border: Border(
                bottom: BorderSide(
                  color: AppColors.line.withValues(alpha: 0.6),
                ),
              ),
            ),
      child: Row(
        children: [
          if (onBack != null) ...[
            PgIconButton(
              icon: LucideIcons.chevronLeft,
              label: 'Back',
              onPressed: onBack,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: onBack == null ? 4 : 0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    DefaultTextStyle(
                      style: TextStyle(
                        fontSize: large ? 20 : 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        color: AppColors.fg,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: title!,
                    ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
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
          ),
          ?right,
        ],
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle({
    super.key,
    this.eyebrow,
    required this.title,
    this.right,
  });

  final String? eyebrow;
  final String title;
  final Widget? right;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null)
                  Text(
                    eyebrow!.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.54,
                      color: AppColors.muted,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    letterSpacing: -0.5,
                    color: AppColors.fg,
                  ),
                ),
              ],
            ),
          ),
          ?right,
        ],
      ),
    );
  }
}

class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    required this.child,
    this.topMargin = 28,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Widget child;
  final double topMargin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: AppColors.fg,
                    ),
                  ),
                ),
                if (action != null)
                  GestureDetector(
                    onTap: onAction,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          action!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: 15,
                          color: AppColors.lime,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class PgCard extends StatelessWidget {
  const PgCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.clip = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final inner = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
    if (onTap == null) return inner;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: inner,
      ),
    );
  }
}

class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.right,
    this.onTap,
    this.danger = false,
    this.isLast = false,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;
  final Widget? right;
  final VoidCallback? onTap;
  final bool danger;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: isLast
              ? null
              : const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.line)),
                ),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: danger
                        ? AppColors.bad.withValues(alpha: 0.1)
                        : AppColors.forest.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 18,
                    color: danger ? AppColors.bad : AppColors.lime,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: danger ? AppColors.bad : AppColors.fg,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              right ??
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: AppColors.muted,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class Stat extends StatelessWidget {
  const Stat({
    super.key,
    required this.label,
    required this.value,
    this.sub,
    this.icon,
    this.accent = false,
  });

  final String label;
  final Widget value;
  final Widget? sub;
  final IconData? icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent
            ? AppColors.lime.withValues(alpha: 0.07)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent
              ? AppColors.lime.withValues(alpha: 0.25)
              : AppColors.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.muted,
                  ),
                ),
              ),
              if (icon != null) Icon(icon, size: 16, color: AppColors.lime),
            ],
          ),
          const SizedBox(height: 8),
          DefaultTextStyle(
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              color: AppColors.fg,
            ),
            child: value,
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            DefaultTextStyle(
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
              child: sub!,
            ),
          ],
        ],
      ),
    );
  }
}
