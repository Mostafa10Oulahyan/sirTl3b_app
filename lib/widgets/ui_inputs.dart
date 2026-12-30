import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/tokens.dart';
import '../core/utils/format.dart';

class Field extends StatefulWidget {
  const Field({
    super.key,
    this.label,
    this.icon,
    this.suffix,
    this.hint,
    this.error,
    this.placeholder,
    this.value,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscureText = false,
    this.readOnly = false,
    this.onTap,
    this.maxLength,
    this.textAlign = TextAlign.start,
  });

  final String? label;
  final IconData? icon;
  final Widget? suffix;
  final String? hint;
  final String? error;
  final String? placeholder;
  final String? value;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final bool readOnly;
  final VoidCallback? onTap;
  final int? maxLength;
  final TextAlign textAlign;

  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late final TextEditingController _ctrl;
  final FocusNode _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value ?? '');
    _focus.addListener(() {
      if (mounted) setState(() => _focused = _focus.hasFocus);
    });
  }

  @override
  void didUpdateWidget(covariant Field oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != null && widget.value != _ctrl.text) {
      _ctrl.value = TextEditingValue(
        text: widget.value!,
        selection: TextSelection.collapsed(offset: widget.value!.length),
      );
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = widget.error != null
        ? AppColors.bad.withValues(alpha: 0.6)
        : _focused
            ? AppColors.lime.withValues(alpha: 0.6)
            : AppColors.line;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              widget.label!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.fg.withValues(alpha: 0.85),
              ),
            ),
          ),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18, color: AppColors.muted),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  focusNode: _focus,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  autofillHints: widget.autofillHints,
                  obscureText: widget.obscureText,
                  readOnly: widget.readOnly,
                  onTap: widget.onTap,
                  maxLength: widget.maxLength,
                  textAlign: widget.textAlign,
                  style: const TextStyle(fontSize: 15, color: AppColors.fg),
                  decoration: InputDecoration(
                    hintText: widget.placeholder,
                    hintStyle: TextStyle(
                      fontSize: 15,
                      color: AppColors.muted.withValues(alpha: 0.7),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (widget.suffix != null) ...[
                const SizedBox(width: 8),
                widget.suffix!,
              ],
            ],
          ),
        ),
        if (widget.error != null || widget.hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              widget.error ?? widget.hint!,
              style: TextStyle(
                fontSize: 12,
                color: widget.error != null ? AppColors.bad : AppColors.muted,
              ),
            ),
          ),
      ],
    );
  }
}

class TextArea extends StatefulWidget {
  const TextArea({
    super.key,
    this.label,
    required this.value,
    required this.onChanged,
    this.placeholder,
    this.rows = 4,
  });

  final String? label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? placeholder;
  final int rows;

  @override
  State<TextArea> createState() => _TextAreaState();
}

class _TextAreaState extends State<TextArea> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant TextArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _ctrl.text) {
      _ctrl.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              widget.label!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.fg.withValues(alpha: 0.85),
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: TextField(
            controller: _ctrl,
            onChanged: widget.onChanged,
            maxLines: widget.rows,
            minLines: widget.rows,
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              color: AppColors.fg,
            ),
            decoration: InputDecoration(
              hintText: widget.placeholder,
              hintStyle: TextStyle(
                fontSize: 15,
                color: AppColors.muted.withValues(alpha: 0.7),
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }
}

class PgSelect extends StatelessWidget {
  const PgSelect({
    super.key,
    this.label,
    required this.value,
    required this.onChanged,
    required this.options,
  });

  final String? label;
  final String value;
  final ValueChanged<String> onChanged;
  final List<String> options;

  @override
  Widget build(BuildContext context) {
    final safeVal = options.contains(value) ? value : options.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.fg.withValues(alpha: 0.85),
              ),
            ),
          ),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: safeVal,
              isExpanded: true,
              dropdownColor: AppColors.surface,
              style: const TextStyle(fontSize: 15, color: AppColors.fg),
              iconEnabledColor: AppColors.muted,
              items: options
                  .map(
                    (o) => DropdownMenuItem<String>(
                      value: o,
                      child: Text(o, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class Toggle extends StatelessWidget {
  const Toggle({
    super.key,
    required this.on,
    required this.onChanged,
    this.label,
  });

  final bool on;
  final ValueChanged<bool> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: on,
      label: label,
      child: GestureDetector(
        onTap: () => onChanged(!on),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: on ? AppColors.lime : Colors.white.withValues(alpha: 0.15),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? AppColors.ink : Colors.white,
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SegmentedOption<T> {
  const SegmentedOption({
    required this.value,
    required this.label,
    this.count,
  });

  final T value;
  final Widget label;
  final int? count;
}

class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.value,
    required this.onChanged,
    required this.options,
  });

  final T value;
  final ValueChanged<T> onChanged;
  final List<SegmentedOption<T>> options;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(o.value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: value == o.value
                        ? AppColors.raised
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    border: value == o.value
                        ? Border.all(color: Colors.white.withValues(alpha: 0.1))
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: DefaultTextStyle(
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: value == o.value
                                ? AppColors.fg
                                : AppColors.muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: o.label,
                        ),
                      ),
                      if (o.count != null && o.count! > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: value == o.value
                                ? AppColors.lime
                                : Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${o.count}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: value == o.value
                                  ? AppColors.ink
                                  : AppColors.fg,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PgChip extends StatelessWidget {
  const PgChip({
    super.key,
    this.active = false,
    this.onTap,
    required this.child,
    this.icon,
  });

  final bool active;
  final VoidCallback? onTap;
  final Widget child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? AppColors.lime : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? AppColors.lime : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: active ? AppColors.ink : AppColors.fg,
              ),
              const SizedBox(width: 6),
            ],
            DefaultTextStyle(
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: active
                    ? AppColors.ink
                    : AppColors.fg.withValues(alpha: 0.85),
              ),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class StepperControl extends StatelessWidget {
  const StepperControl({
    super.key,
    required this.value,
    required this.onChanged,
    this.step = 10,
    this.suffix = 'DH',
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int step;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepBtn('−', () => onChanged(max(0, value - step))),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 78),
            child: Text(
              '$value $suffix',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.fg,
              ),
            ),
          ),
          _stepBtn('+', () => onChanged(value + step)),
        ],
      ),
    );
  }

  Widget _stepBtn(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppColors.raised,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 18,
            color: AppColors.fg,
          ),
        ),
      ),
    );
  }
}

class DateStrip extends StatelessWidget {
  const DateStrip({
    super.key,
    required this.value,
    required this.onChanged,
    this.days = 14,
    this.start = 0,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final int days;
  final int start;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: days,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final k = dayKey(start + i);
          final active = k == value;
          final d = fromKey(k);
          final wd = k == dayKey(0)
              ? 'Today'
              : fmtDate(k).split(',').first.toUpperCase();
          return GestureDetector(
            onTap: () => onChanged(k),
            child: Container(
              width: 56,
              height: 68,
              decoration: BoxDecoration(
                color: active ? AppColors.lime : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: active ? AppColors.lime : AppColors.line,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    wd,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: active
                          ? AppColors.ink.withValues(alpha: 0.7)
                          : AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${d.day}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: active ? AppColors.ink : AppColors.fg,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

enum SlotVisual {
  available,
  peak,
  selected,
  selected2h,
  selected2hNext,
  booked,
  unavailable,
  pending,
  blocked,
}

class SlotChip extends StatelessWidget {
  const SlotChip({
    super.key,
    required this.time,
    this.price,
    required this.state,
    this.subtitleOverride,
    this.onTap,
  });

  final String time;
  final int? price;
  final SlotVisual state;
  final String? subtitleOverride;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = state == SlotVisual.booked ||
        state == SlotVisual.unavailable ||
        state == SlotVisual.blocked ||
        state == SlotVisual.pending;

    final Color bg;
    final Color border;
    final Color titleColor;
    final Color subColor;
    final bool strike = state == SlotVisual.booked;

    switch (state) {
      case SlotVisual.available:
        bg = AppColors.surface;
        border = AppColors.line;
        titleColor = AppColors.fg;
        subColor = AppColors.muted;
      case SlotVisual.peak:
        bg = AppColors.warn.withValues(alpha: 0.06);
        border = AppColors.warn.withValues(alpha: 0.3);
        titleColor = AppColors.fg;
        subColor = AppColors.warn;
      case SlotVisual.selected:
        bg = AppColors.lime;
        border = AppColors.lime;
        titleColor = AppColors.ink;
        subColor = AppColors.ink.withValues(alpha: 0.72);
      case SlotVisual.selected2h:
        bg = AppColors.sky;
        border = AppColors.sky;
        titleColor = AppColors.ink;
        subColor = AppColors.ink.withValues(alpha: 0.78);
      case SlotVisual.selected2hNext:
        bg = AppColors.sky.withValues(alpha: 0.22);
        border = AppColors.sky;
        titleColor = AppColors.sky;
        subColor = AppColors.sky.withValues(alpha: 0.9);
      case SlotVisual.booked:
      case SlotVisual.pending:
        bg = Colors.white.withValues(alpha: 0.03);
        border = Colors.transparent;
        titleColor = AppColors.muted.withValues(alpha: 0.6);
        subColor = AppColors.muted.withValues(alpha: 0.6);
      case SlotVisual.blocked:
        bg = Colors.white.withValues(alpha: 0.035);
        border = Colors.transparent;
        titleColor = AppColors.muted.withValues(alpha: 0.6);
        subColor = AppColors.muted.withValues(alpha: 0.6);
      case SlotVisual.unavailable:
        bg = Colors.white.withValues(alpha: 0.02);
        border = Colors.transparent;
        titleColor = AppColors.muted.withValues(alpha: 0.4);
        subColor = AppColors.muted.withValues(alpha: 0.4);
    }

    final sub = subtitleOverride ??
        switch (state) {
          SlotVisual.booked || SlotVisual.pending => 'Booked',
          SlotVisual.blocked => 'Closed',
          SlotVisual.unavailable => 'Unavailable',
          SlotVisual.selected2hNext => '+2nd hour',
          _ => price != null ? fmtDH(price!) : '',
        };

    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 60,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: border,
            width: (state == SlotVisual.selected2h ||
                    state == SlotVisual.selected2hNext)
                ? 1.5
                : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              time,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: titleColor,
                decoration: strike ? TextDecoration.lineThrough : null,
              ),
            ),
            if (sub.isNotEmpty)
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: (state == SlotVisual.selected2h ||
                          state == SlotVisual.selected2hNext)
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: subColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
