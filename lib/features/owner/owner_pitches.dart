import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import '../../state/app_store.dart';
import '../../state/nav_stack.dart';
import '../../widgets/ui.dart';
import '../venue/venue_widgets.dart';

class PitchesTab extends StatelessWidget {
  const PitchesTab({super.key, required this.nav});
  final NavStack nav;

  @override
  Widget build(BuildContext context) {
    final v = useVenue(context);
    final s = v.store;
    final pitches = v.venuePitches;

    return Screen(
      children: [
        PageTitle(
          eyebrow: '${pitches.length} pitches',
          title: 'Your pitches',
          right: PgButton(
            size: PgButtonSize.sm,
            icon: LucideIcons.plus,
            onPressed: () => nav.push('pitchForm'),
            child: const Text('Add'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(
            children: [
              for (final p in pitches) ...[
                () {
                  final free = s.availableCount(p.id);
                  final total = s.slotsFor(p.id, dayKey(0)).length;
                  final occ = total > 0
                      ? (((total - free) / total) * 100).round()
                      : 0;
                  final month = v.venueBookings
                      .where((b) => b.pitchId == p.id)
                      .length;

                  return PgCard(
                    clip: true,
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () => nav.push('pitchForm', {'id': p.id}),
                          child: SizedBox(
                            height: 144,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(p.images.first, fit: BoxFit.cover),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [
                                        Colors.black.withValues(alpha: 0.6),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  top: 12,
                                  child: StatusBadge(
                                    status: p.status == PitchStatus.pending
                                        ? 'review'
                                        : p.status.name,
                                    label: p.status == PitchStatus.pending
                                        ? 'In review'
                                        : null,
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  bottom: 12,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.fg,
                                        ),
                                      ),
                                      Text(
                                        '${p.format.label} · ${p.surface}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.fg
                                              .withValues(alpha: 0.75),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              _metricCol(
                                p.status == PitchStatus.published
                                    ? (total > 0 ? '$free/$total' : 'Closed')
                                    : '—',
                                'Free today',
                              ),
                              Container(
                                width: 1,
                                height: 32,
                                color: AppColors.line,
                              ),
                              _metricCol(
                                p.status == PitchStatus.published
                                    ? '$occ%'
                                    : '—',
                                'Occupancy',
                              ),
                              Container(
                                width: 1,
                                height: 32,
                                color: AppColors.line,
                              ),
                              _metricCol(
                                p.rating > 0
                                    ? p.rating.toStringAsFixed(1)
                                    : 'New',
                                '$month bookings',
                              ),
                            ],
                          ),
                        ),
                        if (p.status == PitchStatus.pending)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.warn.withValues(alpha: 0.06),
                              border: const Border(
                                top: BorderSide(color: AppColors.line),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  LucideIcons.clock,
                                  size: 14,
                                  color: AppColors.warn,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Under review by SIR TL3B · usually within 24h',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.warn,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Container(
                          decoration: const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: AppColors.line),
                            ),
                          ),
                          child: Row(
                            children: [
                              _cardAction(
                                LucideIcons.pencil,
                                'Edit',
                                () => nav.push('pitchForm', {'id': p.id}),
                              ),
                              Container(
                                width: 1,
                                height: 42,
                                color: AppColors.line,
                              ),
                              _cardAction(
                                LucideIcons.tag,
                                'Pricing',
                                () => nav.push('pricing'),
                              ),
                              Container(
                                width: 1,
                                height: 42,
                                color: AppColors.line,
                              ),
                              _cardAction(
                                LucideIcons.clock,
                                'Hours',
                                () => nav.push('availability'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }(),
                const SizedBox(height: 12),
              ],
              GestureDetector(
                onTap: () => nav.push('pitchForm'),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: const Column(
                    children: [
                      Icon(LucideIcons.plus, size: 24, color: AppColors.muted),
                      SizedBox(height: 8),
                      Text(
                        'Add another pitch',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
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

  Widget _metricCol(String val, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(
            val,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.fg,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _cardAction(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: AppColors.fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PitchFormScreen extends StatefulWidget {
  const PitchFormScreen({super.key, this.id, required this.nav});
  final String? id;
  final NavStack nav;

  @override
  State<PitchFormScreen> createState() => _PitchFormScreenState();
}

class _PitchFormScreenState extends State<PitchFormScreen> {
  late Pitch _d;
  late bool _publish;
  bool _uploading = false;
  String? _gps;
  bool _isEdit = false;
  PitchStatus? _existingStatus;
  Timer? _uploadTimer;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppStore>();
    final existing = widget.id != null ? s.maybePitchById(widget.id!) : null;
    _isEdit = existing != null;
    _existingStatus = existing?.status;
    _d = existing ??
        Pitch(
          id: s.newId('p'),
          name: '',
          city: s.business.city,
          area: '',
          address: s.business.address,
          format: PitchFormat.f5v5,
          surface: 'Synthetic turf',
          price: 200,
          peakPrice: 250,
          weekendPrice: 260,
          peakFrom: 19,
          rating: 0,
          reviewCount: 0,
          distance: 2.4,
          images: const [AppImages.casablanca],
          facilities: const ['Floodlights', 'Changing rooms'],
          open: '09:00',
          close: '00:00',
          description: '',
          status: PitchStatus.pending,
          tenantId: s.activeTenantId,
          x: 55,
          y: 48,
          phone: s.business.phone,
        );
    _publish = existing != null ? existing.status != PitchStatus.draft : true;
    _gps = existing != null ? '33.5951° N, 7.6328° W' : null;
  }

  @override
  void dispose() {
    _uploadTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final valid = _d.name.trim().length > 2 &&
        _d.images.isNotEmpty &&
        _d.address.trim().length > 2;

    void save() {
      final PitchStatus status = !_publish
          ? PitchStatus.draft
          : _existingStatus == PitchStatus.published
              ? PitchStatus.published
              : PitchStatus.pending;
      final area = _d.area.isNotEmpty
          ? _d.area
          : _d.address.split(',').last.trim();
      s.savePitch(
        _d.copyWith(
          status: status,
          area: area,
          submittedAt: DateTime.now().millisecondsSinceEpoch,
        ),
        !_isEdit,
      );
      s.toast(
        status == PitchStatus.pending
            ? 'Submitted for review · usually live within 24h'
            : status == PitchStatus.draft
                ? 'Saved as draft'
                : 'Pitch updated',
      );
      widget.nav.pop();
    }

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          onPressed: valid ? save : null,
          child: Text(
            _isEdit
                ? 'Save changes'
                : _publish
                    ? 'Submit for review'
                    : 'Save draft',
          ),
        ),
      ),
      children: [
        TopBar(
          title: Text(_isEdit ? 'Edit pitch' : 'Add new pitch'),
          subtitle: _isEdit ? _d.name : null,
          onBack: widget.nav.pop,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormBlock(
                title: 'Photos',
                hint: 'Add at least 1 photo. The first is your cover.',
                children: [
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    children: [
                      for (int i = 0; i < _d.images.length; i++)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(_d.images[i], fit: BoxFit.cover),
                              if (i == 0)
                                Positioned(
                                  left: 6,
                                  bottom: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          AppColors.ink.withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'Cover',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.fg,
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                right: 6,
                                top: 6,
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    final list = [..._d.images]..removeAt(i);
                                    _d = _d.copyWith(images: list);
                                  }),
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          AppColors.ink.withValues(alpha: 0.8),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      LucideIcons.x,
                                      size: 13,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (_d.images.length < 6)
                        GestureDetector(
                          onTap: () {
                            if (_uploading) return;
                            setState(() => _uploading = true);
                            _uploadTimer = Timer(
                              const Duration(milliseconds: 700),
                              () {
                                if (!mounted) return;
                                final next = AppImages.photoLibrary[
                                    _d.images.length %
                                        AppImages.photoLibrary.length];
                                setState(() {
                                  _uploading = false;
                                  _d = _d.copyWith(
                                    images: [..._d.images, next],
                                  );
                                });
                              },
                            );
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_uploading)
                                  const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.muted,
                                    ),
                                  )
                                else
                                  const Icon(
                                    LucideIcons.imagePlus,
                                    size: 22,
                                    color: AppColors.muted,
                                  ),
                                const SizedBox(height: 4),
                                Text(
                                  _uploading ? 'Uploading' : 'Add photo',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              FormBlock(
                title: 'Basics',
                children: [
                  Field(
                    label: 'Pitch name',
                    placeholder: 'e.g. Atlas Football — Pitch C',
                    value: _d.name,
                    onChanged: (v) => setState(() => _d = _d.copyWith(name: v)),
                  ),
                  TextArea(
                    label: 'Description',
                    value: _d.description,
                    onChanged: (v) =>
                        setState(() => _d = _d.copyWith(description: v)),
                    placeholder: 'Surface, lighting, what makes it special…',
                    rows: 3,
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Format',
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
                        crossAxisCount: 4,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 2.1,
                        children: [
                          for (final f in formats)
                            PgChip(
                              active: _d.format == f,
                              onTap: () =>
                                  setState(() => _d = _d.copyWith(format: f)),
                              child: Text(f.label),
                            ),
                        ],
                      ),
                    ],
                  ),
                  PgSelect(
                    label: 'Surface',
                    value: _d.surface,
                    onChanged: (v) =>
                        setState(() => _d = _d.copyWith(surface: v)),
                    options: const [
                      'Synthetic turf',
                      'FIFA Quality synthetic',
                      'Hybrid synthetic',
                      'Indoor synthetic',
                      'Natural grass',
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              FormBlock(
                title: 'Location',
                children: [
                  PgSelect(
                    label: 'City',
                    value: _d.city,
                    onChanged: (v) =>
                        setState(() => _d = _d.copyWith(city: v)),
                    options: cities,
                  ),
                  Field(
                    label: 'Address',
                    icon: LucideIcons.mapPin,
                    value: _d.address,
                    onChanged: (v) =>
                        setState(() => _d = _d.copyWith(address: v)),
                  ),
                  const MiniMap(height: 144),
                  PgButton(
                    variant: PgButtonVariant.outline,
                    full: true,
                    icon: LucideIcons.locate,
                    onPressed: () =>
                        setState(() => _gps = '33.5951° N, 7.6328° W'),
                    child: Text(
                      _gps != null
                          ? 'GPS pinned · $_gps'
                          : 'Pin current GPS location',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              FormBlock(
                title: 'Facilities',
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final fc in facilities)
                        PgChip(
                          icon: facilityIcon[fc],
                          active: _d.facilities.contains(fc),
                          onTap: () => setState(() {
                            final next = _d.facilities.contains(fc)
                                ? _d.facilities.where((x) => x != fc).toList()
                                : [..._d.facilities, fc];
                            _d = _d.copyWith(facilities: next);
                          }),
                          child: Text(fc),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              FormBlock(
                title: 'Prices per hour',
                children: [
                  PgCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        _priceRow(
                          'Off-peak',
                          _d.price,
                          (v) => setState(() => _d = _d.copyWith(price: v)),
                        ),
                        _priceRow(
                          'Peak (evenings)',
                          _d.peakPrice,
                          (v) =>
                              setState(() => _d = _d.copyWith(peakPrice: v)),
                        ),
                        _priceRow(
                          'Weekend',
                          _d.weekendPrice,
                          (v) =>
                              setState(() => _d = _d.copyWith(weekendPrice: v)),
                          isLast: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              FormBlock(
                title: 'Opening hours',
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: PgSelect(
                          label: 'Opens',
                          value: _d.open,
                          onChanged: (v) =>
                              setState(() => _d = _d.copyWith(open: v)),
                          options: hourOptions.sublist(0, hourOptions.length - 1),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: PgSelect(
                          label: 'Closes',
                          value: _d.close,
                          onChanged: (v) =>
                              setState(() => _d = _d.copyWith(close: v)),
                          options: hourOptions.sublist(1),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              PgCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Publish on marketplace',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.fg,
                            ),
                          ),
                          Text(
                            _existingStatus == PitchStatus.published
                                ? 'Visible to players now'
                                : 'New listings are verified by our team first',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Toggle(
                      on: _publish,
                      onChanged: (v) => setState(() => _publish = v),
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

  Widget _priceRow(String label, int val, ValueChanged<int> onChanged,
      {bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppColors.fg),
          ),
          StepperControl(value: val, onChanged: onChanged),
        ],
      ),
    );
  }
}

class FormBlock extends StatelessWidget {
  const FormBlock({
    super.key,
    required this.title,
    this.hint,
    required this.children,
  });

  final String title;
  final String? hint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.fg,
          ),
        ),
        if (hint != null)
          Text(
            hint!,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        const SizedBox(height: 12),
        for (int i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
