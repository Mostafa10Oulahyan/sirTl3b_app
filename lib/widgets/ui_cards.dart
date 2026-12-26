import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../state/app_store.dart';
import 'ui_base.dart';

enum PitchCardVariant { large, row, feature }

class PitchCard extends StatelessWidget {
  const PitchCard({
    super.key,
    required this.pitch,
    required this.onOpen,
    this.variant = PitchCardVariant.large,
    this.slotsLeft,
  });

  final Pitch pitch;
  final VoidCallback onOpen;
  final PitchCardVariant variant;
  final int? slotsLeft;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final fav = store.favorites.contains(pitch.id);

    Widget? availWidget() {
      if (slotsLeft == null) return null;
      if (slotsLeft == 0) {
        return const Text(
          'Fully booked today',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.bad,
          ),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.lime,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$slotsLeft slots today',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.lime,
              ),
            ),
          ),
        ],
      );
    }

    if (variant == PitchCardVariant.row) {
      final avail = availWidget();
      return PgCard(
        onTap: onOpen,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: PitchPhoto(
                source: pitch.images.firstOrNull,
                width: 96,
                height: 88,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 88),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                pitch.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Rating(value: pitch.rating),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.mapPin,
                              size: 12,
                              color: AppColors.muted,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${pitch.area}, ${pitch.city} · ${pitch.distance} km',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        avail ?? const SizedBox.shrink(),
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(color: AppColors.fg),
                            children: [
                              TextSpan(
                                text: '${pitch.price} DH',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const TextSpan(
                                text: '/h',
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
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final imgHeight = variant == PitchCardVariant.feature ? 168.0 : 190.0;
    final card = PgCard(
      onTap: onOpen,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: imgHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PitchPhoto(source: pitch.images.firstOrNull, fit: BoxFit.cover),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.5),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.1),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Row(
                    children: [
                      Tag(tone: TagTone.dark, child: Text(pitch.format.label)),
                      if (pitch.facilities.contains('Covered')) ...[
                        const SizedBox(width: 6),
                        const Tag(tone: TagTone.dark, child: Text('Indoor')),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: GestureDetector(
                    onTap: () => store.toggleFavorite(pitch.id),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.ink.withValues(alpha: 0.7),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        fav ? Icons.favorite_rounded : LucideIcons.heart,
                        size: 17,
                        color: fav ? AppColors.lime : Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Tag(
                    tone: TagTone.lime,
                    child: Text('${pitch.distance} km away'),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pitch.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${pitch.area}, ${pitch.city}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Rating(value: pitch.rating, count: pitch.reviewCount),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.line)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: availWidget() ??
                            Text(
                              pitch.surface,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                      ),
                      const SizedBox(width: 8),
                      RichText(
                        text: TextSpan(
                          style: const TextStyle(color: AppColors.fg),
                          children: [
                            const TextSpan(
                              text: 'from ',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                            TextSpan(
                              text: '${pitch.price} DH',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const TextSpan(
                              text: '/hour',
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
    );

    if (variant == PitchCardVariant.feature) {
      return SizedBox(width: 280, child: card);
    }
    return card;
  }
}

/// Elevated floating pitch preview card displayed over the Explore MapTiler map.
/// Features a circular glowing pitch avatar with format badge, live slot counter,
/// favorite toggle, dismiss button, and thumb-zone CTA.
class MapPitchPreviewCard extends StatelessWidget {
  const MapPitchPreviewCard({
    super.key,
    required this.pitch,
    required this.onOpen,
    this.slotsLeft,
    this.onClose,
  });

  final Pitch pitch;
  final VoidCallback onOpen;
  final int? slotsLeft;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final fav = store.favorites.contains(pitch.id);
    final hasSlots = slotsLeft == null || slotsLeft! > 0;
    final locationLabel = pitch.area.isNotEmpty && pitch.area != pitch.city
        ? '${pitch.area}, ${pitch.city}'
        : pitch.city;
    final metaLabel = pitch.distance > 0
        ? '$locationLabel · ${pitch.distance.toStringAsFixed(1)} km'
        : '$locationLabel · ${pitch.surface}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xF5151D17),
                Color(0xF70D120E),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppColors.lime.withValues(alpha: 0.28),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: AppColors.lime.withValues(alpha: 0.08),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Circular pitch photo with luminous lime ring & overlapping format badge
                  SizedBox(
                    width: 72,
                    height: 76,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                AppColors.lime,
                                AppColors.lime.withValues(alpha: 0.35),
                                AppColors.forest,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.lime.withValues(alpha: 0.24),
                                blurRadius: 14,
                                spreadRadius: 0.5,
                              ),
                            ],
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.ink,
                            ),
                            child: ClipOval(
                              child: PitchPhoto(
                                source: pitch.images.firstOrNull,
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lime,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.ink,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              pitch.format.label,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                pitch.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                  color: AppColors.fg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (pitch.rating > 0)
                              Rating(value: pitch.rating)
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lime.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color:
                                        AppColors.lime.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: const Text(
                                  'NEW',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: AppColors.lime,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.mapPin,
                              size: 13,
                              color: AppColors.lime,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                metaLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (slotsLeft != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: (hasSlots
                                          ? AppColors.lime
                                          : AppColors.bad)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: hasSlots
                                            ? AppColors.lime
                                            : AppColors.bad,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      hasSlots
                                          ? '$slotsLeft slots today'
                                          : 'Fully booked',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: hasSlots
                                            ? AppColors.lime
                                            : AppColors.bad,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () => store.toggleFavorite(pitch.id),
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.06),
                                  border: Border.all(
                                    color: fav
                                        ? AppColors.lime.withValues(alpha: 0.45)
                                        : AppColors.line,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  fav
                                      ? Icons.favorite_rounded
                                      : LucideIcons.heart,
                                  size: 15,
                                  color: fav ? AppColors.lime : AppColors.muted,
                                ),
                              ),
                            ),
                            if (onClose != null) ...[
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: onClose,
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.06),
                                    border: Border.all(color: AppColors.line),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    LucideIcons.x,
                                    size: 15,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Container(
                padding: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(color: AppColors.fg),
                        children: [
                          TextSpan(
                            text: '${pitch.price} DH',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const TextSpan(
                            text: ' / hour',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.lime.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Book pitch',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          SizedBox(width: 5),
                          Icon(
                            LucideIcons.arrowRight,
                            size: 14,
                            color: AppColors.ink,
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
      ),
    );
  }
}

Future<T?> showPgSheet<T>({
  required BuildContext context,
  String? title,
  required Widget Function(BuildContext sheetContext) builder,
  Widget Function(BuildContext sheetContext)? footer,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (ctx) {
      final maxH = MediaQuery.of(ctx).size.height * 0.88;
      final bottom = MediaQuery.of(ctx).viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                              color: AppColors.fg,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.of(ctx).pop(),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.x,
                              size: 17,
                              color: AppColors.fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: builder(ctx),
                  ),
                ),
                if (footer != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: footer(ctx),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showPgDialog({
  required BuildContext context,
  required String title,
  String? body,
  required String confirmLabel,
  required VoidCallback onConfirm,
  PgButtonVariant tone = PgButtonVariant.primary,
  Widget? content,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: AppColors.fg,
                ),
              ),
              if (body != null) ...[
                const SizedBox(height: 8),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
              if (content != null) ...[
                const SizedBox(height: 12),
                content,
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: PgButton(
                      variant: PgButtonVariant.secondary,
                      full: true,
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Not now'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PgButton(
                      variant: tone,
                      full: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        onConfirm();
                      },
                      child: Text(confirmLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class Toaster extends StatelessWidget {
  const Toaster({super.key});

  @override
  Widget build(BuildContext context) {
    final toasts = context.select<AppStore, List<ToastMessage>>((s) => s.toasts);
    if (toasts.isEmpty) return const SizedBox.shrink();
    return Positioned(
      left: 16,
      right: 16,
      top: 12,
      child: IgnorePointer(
        child: Column(
          children: [
            for (final t in toasts)
              Container(
                key: ValueKey(t.id),
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.raised.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(
                      t.tone == ToastTone.error
                          ? LucideIcons.circleAlert
                          : t.tone == ToastTone.info
                              ? LucideIcons.info
                              : LucideIcons.circleCheck,
                      size: 18,
                      color: t.tone == ToastTone.error
                          ? AppColors.bad
                          : AppColors.lime,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        t.text,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.line),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 28, color: AppColors.lime),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.fg,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.muted,
              ),
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 20),
            PgButton(
              size: PgButtonSize.sm,
              onPressed: onAction,
              child: Text(action!),
            ),
          ],
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Something went wrong',
    this.body =
        'We couldn’t load this right now. Check your connection and try again.',
    required this.onRetry,
  });

  final String title;
  final String body;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.bad.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.bad.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          const Icon(LucideIcons.circleAlert, size: 28, color: AppColors.bad),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: AppColors.fg,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          PgButton(
            size: PgButtonSize.sm,
            variant: PgButtonVariant.secondary,
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class SuccessMark extends StatefulWidget {
  const SuccessMark({super.key, this.size = 76});
  final double size;

  @override
  State<SuccessMark> createState() => _SuccessMarkState();
}

class _SuccessMarkState extends State<SuccessMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) {
              final v = _ctrl.value;
              return Container(
                width: widget.size + 28 * v,
                height: widget.size + 28 * v,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.lime.withValues(alpha: (1 - v) * 0.45),
                    width: 3,
                  ),
                ),
              );
            },
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.lime,
            ),
            alignment: Alignment.center,
            child: Icon(
              LucideIcons.check,
              size: widget.size * 0.45,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height, this.width, this.radius = 12});

  final double? height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1 + _ctrl.value * 2, 0),
              end: Alignment(1 + _ctrl.value * 2, 0),
              colors: [
                Colors.white.withValues(alpha: 0.04),
                Colors.white.withValues(alpha: 0.09),
                Colors.white.withValues(alpha: 0.04),
              ],
            ),
          ),
        );
      },
    );
  }
}

class PitchSkeleton extends StatelessWidget {
  const PitchSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          const Skeleton(width: 96, height: 88, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Skeleton(height: 16, width: 150, radius: 6),
                SizedBox(height: 8),
                Skeleton(height: 12, width: 100, radius: 6),
                SizedBox(height: 20),
                Skeleton(height: 12, width: 80, radius: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FakeLoadBuilder extends StatefulWidget {
  const FakeLoadBuilder({
    super.key,
    required this.depsKey,
    this.durationMs = 450,
    required this.builder,
  });

  final Object? depsKey;
  final int durationMs;
  final Widget Function(BuildContext context, bool loading) builder;

  @override
  State<FakeLoadBuilder> createState() => _FakeLoadBuilderState();
}

class _FakeLoadBuilderState extends State<FakeLoadBuilder> {
  bool _loading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _trigger();
  }

  @override
  void didUpdateWidget(covariant FakeLoadBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.depsKey != widget.depsKey) {
      _trigger();
    }
  }

  void _trigger() {
    _timer?.cancel();
    _loading = true;
    _timer = Timer(Duration(milliseconds: widget.durationMs), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _loading);
}

class PgTabItem<T> {
  const PgTabItem({
    required this.value,
    required this.label,
    required this.icon,
    this.badge,
  });

  final T value;
  final String label;
  final IconData icon;
  final int? badge;
}

class PgTabBar<T> extends StatelessWidget {
  const PgTabBar({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  final List<PgTabItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      constraints: BoxConstraints(
        minHeight: 72 + (bottom > 0 ? bottom * 0.5 : 0),
      ),
      padding: EdgeInsets.fromLTRB(8, 6, 8, bottom > 0 ? bottom * 0.5 + 8 : 10),
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.95),
        border: const Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(item.value),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 28,
                          decoration: BoxDecoration(
                            color: item.value == value
                                ? AppColors.lime.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            item.icon,
                            size: 21,
                            color: item.value == value
                                ? AppColors.lime
                                : AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: item.value == value
                                ? AppColors.lime
                                : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                    if (item.badge != null && item.badge! > 0)
                      Positioned(
                        top: 2,
                        right: 12,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 17,
                            minHeight: 17,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.ink, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${item.badge}',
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
              ),
            ),
        ],
      ),
    );
  }
}
