import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/location/location_service.dart';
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
                                PitchPhoto(
                                  source: p.images.firstOrNull,
                                  fit: BoxFit.cover,
                                ),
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

class _DraftPitchPhoto {
  const _DraftPitchPhoto({
    this.url,
    this.bytes,
    this.storagePath,
  });

  final String? url;
  final Uint8List? bytes;
  final String? storagePath;
}

class PitchFormScreen extends StatefulWidget {
  const PitchFormScreen({super.key, this.id, required this.nav});
  final String? id;
  final NavStack nav;

  @override
  State<PitchFormScreen> createState() => _PitchFormScreenState();
}

class _PitchFormScreenState extends State<PitchFormScreen> {
  static const Map<String, (double lat, double lng)> _cityCoords = {
    'Casablanca': (33.5731, -7.5898),
    'Rabat': (34.0209, -6.8416),
    'Marrakech': (31.6295, -7.9811),
    'Tangier': (35.7595, -5.8340),
    'Tetouan': (35.5889, -5.3626),
    'Agadir': (30.4278, -9.5981),
    'Fes': (34.0181, -5.0078),
    'Meknes': (33.8935, -5.5547),
    'Oujda': (34.6814, -1.9086),
    'Kenitra': (34.2610, -6.5802),
  };

  final MapTilerMapController _mapCtrl = MapTilerMapController();
  late Pitch _d;
  late List<_DraftPitchPhoto> _photos;
  late bool _publish;
  late String _draftKey;
  double? _pinLat;
  double? _pinLng;
  bool _uploading = false;
  bool _locating = false;
  bool _saving = false;
  String? _saveError;
  bool _isEdit = false;
  PitchStatus? _existingStatus;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppStore>();
    final existing = widget.id != null ? s.maybePitchById(widget.id!) : null;
    _isEdit = existing != null;
    _existingStatus = existing?.status;
    _draftKey = existing?.id ?? 'draft_${DateTime.now().millisecondsSinceEpoch}';

    final defaultCity = s.business.city.trim().isNotEmpty
        ? s.business.city.trim()
        : (s.profile.city.trim().isNotEmpty ? s.profile.city.trim() : 'Casablanca');

    _d = existing ??
        Pitch(
          id: s.newId('p'),
          name: '',
          city: defaultCity,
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
          distance: 0,
          images: const [],
          facilities: const ['Floodlights', 'Changing rooms'],
          open: '09:00',
          close: '00:00',
          description: '',
          status: PitchStatus.pending,
          tenantId: s.activeTenantId,
          x: 50,
          y: 50,
        );

    _photos = [
      for (final url in _d.images) _DraftPitchPhoto(url: url),
    ];
    _publish = existing != null ? existing.status != PitchStatus.draft : true;

    if (existing != null && existing.lat != null && existing.lng != null) {
      _pinLat = existing.lat;
      _pinLng = existing.lng;
    } else if (s.userLat != null && s.userLng != null) {
      _pinLat = s.userLat;
      _pinLng = s.userLng;
    } else {
      final c = _cityCoords[_d.city] ?? (33.5731, -7.5898);
      _pinLat = c.$1;
      _pinLng = c.$2;
    }
  }

  Future<void> _importPhotos(AppStore s) async {
    if (_uploading || _photos.length >= 6) return;
    final picker = ImagePicker();
    List<XFile> picked = const [];
    try {
      picked = await picker.pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1200,
        imageQuality: 84,
      );
    } catch (_) {
      final single = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1200,
        imageQuality: 84,
      );
      if (single != null) picked = [single];
    }
    if (picked.isEmpty || !mounted) return;

    final remaining = 6 - _photos.length;
    final batch = picked.take(remaining).toList();
    setState(() => _uploading = true);

    try {
      for (final file in batch) {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        final parts = file.name.split('.');
        final ext = parts.length > 1 ? parts.last : 'jpg';
        final uploaded = await s.uploadPitchPhoto(
          pitchKey: _draftKey,
          bytes: bytes,
          extension: ext,
        );
        if (!mounted) return;
        setState(() {
          _photos.add(
            _DraftPitchPhoto(
              url: uploaded.publicUrl,
              bytes: bytes,
              storagePath: uploaded.storagePath.isNotEmpty
                  ? uploaded.storagePath
                  : null,
            ),
          );
          _syncDraftImages();
        });
      }
      if (mounted) {
        s.toast(
          batch.length == 1
              ? 'Photo imported & uploaded'
              : '${batch.length} photos imported & uploaded',
        );
      }
    } catch (e) {
      if (mounted) {
        s.toast('Could not upload photo: $e', ToastTone.error);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _syncDraftImages() {
    _d = _d.copyWith(
      images: [
        for (final p in _photos)
          if ((p.url ?? '').isNotEmpty) p.url!,
      ],
    );
  }

  Future<void> _locateMe(AppStore s) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final detected = await LocationService.detectCurrentLocation();
      if (!mounted) return;
      if (detected != null && detected.error == null) {
        setState(() {
          _pinLat = detected.lat;
          _pinLng = detected.lng;
          if (detected.hasCity) {
            _d = _d.copyWith(city: detected.city!);
          }
        });
        _mapCtrl.moveTo(detected.lat, detected.lng, zoom: 15.2);
        s.toast(
          detected.hasCity
              ? 'Pinned at your GPS location (${detected.city})'
              : 'Pinned at your GPS location',
        );
      } else {
        s.toast(
          detected?.error ?? 'Could not detect GPS location.',
          ToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _onMapTap(double lat, double lng) {
    setState(() {
      _pinLat = lat;
      _pinLng = lng;
    });
  }

  Future<void> _save(AppStore s) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final PitchStatus status = !_publish
          ? PitchStatus.draft
          : _existingStatus == PitchStatus.published
              ? PitchStatus.published
              : PitchStatus.pending;
      final area = _d.area.isNotEmpty
          ? _d.area
          : (_d.address.contains(',')
              ? _d.address.split(',').last.trim()
              : _d.city);

      final uploadedImages = <({String storagePath, String publicUrl})>[
        for (final p in _photos)
          if ((p.storagePath ?? '').isNotEmpty && (p.url ?? '').isNotEmpty)
            (storagePath: p.storagePath!, publicUrl: p.url!),
      ];

      final toSave = _d.copyWith(
        status: status,
        area: area,
        lat: _pinLat,
        lng: _pinLng,
        images: [
          for (final p in _photos)
            if ((p.url ?? '').isNotEmpty) p.url!,
        ],
        submittedAt: DateTime.now().millisecondsSinceEpoch,
      );

      await s.savePitchToSupabase(
        pitch: toSave,
        isNew: !_isEdit,
        uploadedImages: uploadedImages,
        submitForReview: _publish,
      );

      if (!mounted) return;
      s.toast(
        status == PitchStatus.pending
            ? 'Pitch saved with map pin & submitted for review'
            : status == PitchStatus.draft
                ? 'Pitch saved as draft'
                : 'Pitch updated on marketplace map',
      );
      widget.nav.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saveError = e.toString().replaceFirst('Exception: ', '');
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final cityOptions = [
      ...cities,
      if (_d.city.trim().isNotEmpty && !cities.contains(_d.city.trim()))
        _d.city.trim(),
    ];
    final selectedCity =
        cityOptions.contains(_d.city) ? _d.city : cityOptions.first;
    final hasPin = _pinLat != null && _pinLng != null;
    final valid = _d.name.trim().length > 2 &&
        _photos.isNotEmpty &&
        _d.address.trim().length > 2 &&
        hasPin &&
        !_uploading &&
        !_saving;

    final mapLat = _pinLat ?? (_cityCoords[selectedCity]?.$1 ?? 33.5731);
    final mapLng = _pinLng ?? (_cityCoords[selectedCity]?.$2 ?? -7.5898);

    return Screen(
      animate: ScreenAnimation.pushIn,
      footer: Footer(
        child: PgButton(
          full: true,
          size: PgButtonSize.lg,
          loading: _saving,
          onPressed: valid ? () => _save(s) : null,
          child: Text(
            _saving
                ? 'Saving pitch…'
                : _isEdit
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
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FormBlock(
                    title: 'Pitch photos',
                    hint:
                        'Import up to 6 real photos from your device. Tap any photo to set it as Cover.',
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 520 ? 3 : 2;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _photos.length +
                                (_photos.length < 6 ? 1 : 0),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 1.25,
                            ),
                            itemBuilder: (_, i) {
                              if (i == _photos.length) {
                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => _importPhotos(s),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: AppColors.lime
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          if (_uploading)
                                            const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.lime,
                                              ),
                                            )
                                          else
                                            const Icon(
                                              LucideIcons.imagePlus,
                                              size: 24,
                                              color: AppColors.lime,
                                            ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _uploading
                                                ? 'Uploading…'
                                                : 'Import photos',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                          Text(
                                            '${_photos.length}/6 added',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }

                              final photo = _photos[i];
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: GestureDetector(
                                  onTap: i == 0
                                      ? null
                                      : () => setState(() {
                                            final moved = _photos.removeAt(i);
                                            _photos.insert(0, moved);
                                            _syncDraftImages();
                                          }),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      PitchPhoto(
                                        source: photo.url,
                                        bytes: photo.bytes,
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        left: 8,
                                        bottom: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: i == 0
                                                ? AppColors.lime
                                                : AppColors.ink
                                                    .withValues(alpha: 0.8),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            i == 0 ? 'Cover' : 'Set cover',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: i == 0
                                                  ? AppColors.ink
                                                  : AppColors.fg,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 6,
                                        top: 6,
                                        child: GestureDetector(
                                          onTap: () => setState(() {
                                            _photos.removeAt(i);
                                            _syncDraftImages();
                                          }),
                                          child: Container(
                                            width: 26,
                                            height: 26,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: AppColors.ink
                                                  .withValues(alpha: 0.85),
                                            ),
                                            alignment: Alignment.center,
                                            child: const Icon(
                                              LucideIcons.x,
                                              size: 14,
                                              color: AppColors.fg,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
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
                        onChanged: (v) =>
                            setState(() => _d = _d.copyWith(name: v)),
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
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final f in formats)
                                PgChip(
                                  active: _d.format == f,
                                  onTap: () => setState(
                                      () => _d = _d.copyWith(format: f)),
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
                    title: 'Pitch location on map',
                    hint:
                        'Tap anywhere on the map or drag the green marker to pinpoint your pitch. Players will see this exact pin on Explore.',
                    children: [
                      PgSelect(
                        label: 'City',
                        value: selectedCity,
                        onChanged: (v) {
                          final c = _cityCoords[v];
                          setState(() {
                            _d = _d.copyWith(city: v);
                            if (c != null) {
                              _pinLat = c.$1;
                              _pinLng = c.$2;
                            }
                          });
                          if (c != null) {
                            _mapCtrl.moveTo(c.$1, c.$2, zoom: 13.0);
                          }
                        },
                        options: cityOptions,
                      ),
                      Field(
                        label: 'Address / neighborhood',
                        icon: LucideIcons.mapPin,
                        placeholder: 'e.g. Avenue Mohammed V, Hay Salam',
                        value: _d.address,
                        onChanged: (v) =>
                            setState(() => _d = _d.copyWith(address: v)),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          height: 248,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.lime.withValues(alpha: 0.25),
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              MapTilerMapView(
                                centerLat: mapLat,
                                centerLng: mapLng,
                                zoom: 13.8,
                                controller: _mapCtrl,
                                onMapTap: _onMapTap,
                                markers: [
                                  MapTilerMarker(
                                    id: 'pitch-pin',
                                    lat: mapLat,
                                    lng: mapLng,
                                    isPin: true,
                                    selected: true,
                                  ),
                                ],
                              ),
                              Positioned(
                                left: 10,
                                top: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.ink.withValues(alpha: 0.88),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color:
                                          AppColors.lime.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        LucideIcons.mapPin,
                                        size: 13,
                                        color: AppColors.lime,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${mapLat.toStringAsFixed(5)}, ${mapLng.toStringAsFixed(5)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.fg,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                bottom: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.ink.withValues(alpha: 0.82),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'Tap map or drag pin to move',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      PgButton(
                        variant: PgButtonVariant.outline,
                        full: true,
                        icon: LucideIcons.locateFixed,
                        loading: _locating,
                        onPressed: () => _locateMe(s),
                        child: Text(
                          _locating
                              ? 'Detecting your GPS location…'
                              : 'Pin my current GPS location',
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
                                    ? _d.facilities
                                        .where((x) => x != fc)
                                        .toList()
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
                              'Peak hours',
                              _d.peakPrice,
                              (v) => setState(
                                  () => _d = _d.copyWith(peakPrice: v)),
                            ),
                            _priceRow(
                              'Weekend',
                              _d.weekendPrice,
                              (v) => setState(
                                  () => _d = _d.copyWith(weekendPrice: v)),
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
                    hint: 'Enable 24 hours or choose custom open and close times.',
                    children: [
                      PgCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _d.is24Hours
                                    ? AppColors.lime.withValues(alpha: 0.16)
                                    : AppColors.raised,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                LucideIcons.clock,
                                size: 17,
                                color: _d.is24Hours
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
                                    'Open 24 hours',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.fg,
                                    ),
                                  ),
                                  Text(
                                    _d.is24Hours
                                        ? 'Players can book any hour (00:00 – 24:00)'
                                        : 'Currently open ${_d.open} – ${_d.close}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Toggle(
                              on: _d.is24Hours,
                              onChanged: (v) => setState(() {
                                if (v) {
                                  _d = _d.copyWith(
                                    open: '00:00',
                                    close: '00:00',
                                  );
                                } else {
                                  _d = _d.copyWith(
                                    open: '08:00',
                                    close: '23:00',
                                  );
                                }
                              }),
                            ),
                          ],
                        ),
                      ),
                      if (!_d.is24Hours)
                        Row(
                          children: [
                            Expanded(
                              child: PgSelect(
                                label: 'Opens',
                                value: allOpenHourOptions.contains(_d.open)
                                    ? _d.open
                                    : '08:00',
                                onChanged: (v) =>
                                    setState(() => _d = _d.copyWith(open: v)),
                                options: allOpenHourOptions,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PgSelect(
                                label: 'Closes',
                                value: allCloseHourOptions.contains(_d.close)
                                    ? _d.close
                                    : '23:00',
                                onChanged: (v) =>
                                    setState(() => _d = _d.copyWith(close: v)),
                                options: allCloseHourOptions,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _buildPeakHoursBlock(),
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
                                    ? 'Visible to players on Explore map now'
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
                  if (_saveError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _saveError!,
                      style:
                          const TextStyle(fontSize: 12.5, color: AppColors.bad),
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

  List<int> _openHoursList() {
    if (_d.is24Hours) return [for (int h = 0; h < 24; h++) h];
    final openM = toMin(_d.open);
    final closeM = toMin(_d.close, isClose: true);
    if (closeM > openM) {
      return [for (int m = openM; m < closeM; m += 60) (m ~/ 60) % 24];
    }
    // Overnight schedule (e.g. 18:00 -> 02:00)
    final out = <int>[];
    for (int m = openM; m < 1440; m += 60) {
      out.add((m ~/ 60) % 24);
    }
    for (int m = 0; m < closeM; m += 60) {
      out.add((m ~/ 60) % 24);
    }
    return out;
  }

  Widget _buildPeakHoursBlock() {
    final openHours = _openHoursList();
    final selected = _d.effectivePeakHours.toSet();
    final summary = formatPeakHoursSummary(_d);

    void applyPeakHours(Iterable<int> hours) {
      final list = hours.toSet().toList()..sort();
      setState(() {
        _d = _d.copyWith(
          peakHours: list,
          peakFrom: list.isNotEmpty ? list.first : 24,
        );
      });
    }

    return FormBlock(
      title: 'Peak hours',
      hint: 'Tap the hours that use your Peak price (${fmtDH(_d.peakPrice)}/h). Active: $summary',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PgChip(
              onTap: () => applyPeakHours(
                openHours.where((h) => h >= 18 && h <= 22),
              ),
              child: const Text('Evenings 18–23'),
            ),
            PgChip(
              onTap: () => applyPeakHours(
                openHours.where((h) => h >= 20),
              ),
              child: const Text('Night 20–00'),
            ),
            PgChip(
              onTap: () => applyPeakHours(openHours),
              child: const Text('All open hours'),
            ),
            PgChip(
              onTap: () => setState(() {
                _d = _d.copyWith(peakHours: const [], peakFrom: 24);
              }),
              child: const Text('No peak'),
            ),
          ],
        ),
        PgCard(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in openHours)
                () {
                  final active = selected.contains(h);
                  final label = '${h.toString().padLeft(2, '0')}:00';
                  return GestureDetector(
                    onTap: () {
                      final next = Set<int>.from(selected);
                      if (active) {
                        next.remove(h);
                      } else {
                        next.add(h);
                      }
                      if (next.isEmpty) {
                        setState(() {
                          _d = _d.copyWith(peakHours: const [], peakFrom: 24);
                        });
                      } else {
                        applyPeakHours(next);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.warn.withValues(alpha: 0.18)
                            : AppColors.raised,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active
                              ? AppColors.warn.withValues(alpha: 0.7)
                              : AppColors.line,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (active) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: AppColors.warn,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? AppColors.warn : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }(),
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
