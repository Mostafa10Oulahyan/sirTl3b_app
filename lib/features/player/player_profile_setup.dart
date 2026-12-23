import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/location/location_service.dart';
import '../../core/theme/tokens.dart';
import '../../state/app_store.dart';
import '../../widgets/ui.dart';

/// Post-signup / first-time player profile onboarding screen.
///
/// Shown right after Clerk account creation (or first-time OAuth sign-in) when
/// the player has not yet completed their SIR TL3B profile (`player_profiles.city`
/// is empty). Persists directly to Supabase (`profiles`, `player_profiles`, and
/// `player_preferences`), then transitions smoothly into the Home app.
class PlayerProfileSetupScreen extends StatefulWidget {
  const PlayerProfileSetupScreen({super.key});

  @override
  State<PlayerProfileSetupScreen> createState() =>
      _PlayerProfileSetupScreenState();
}

class _PlayerProfileSetupScreenState extends State<PlayerProfileSetupScreen> {
  static const List<String> _cities = [
    'Casablanca',
    'Rabat',
    'Marrakech',
    'Tangier',
    'Tetouan',
    'Fes',
    'Agadir',
    'Meknes',
    'Oujda',
    'Kenitra',
  ];

  static const List<String> _formats = ['5v5', '6v6', '7v7', '11v11'];

  static const List<String> _positions = [
    'Forward',
    'Midfielder',
    'Defender',
    'Goalkeeper',
  ];

  static const List<(String code, String label)> _locales = [
    ('en', 'English'),
    ('fr', 'Français'),
    ('ar', 'العربية'),
  ];

  late String _name;
  late String _city;
  late String _position;
  late String _format;
  late String _bio;
  late String _locale;
  late String _visibility;

  bool _saving = false;
  bool _uploadingPhoto = false;
  bool _detectingLocation = false;
  String? _nameError;
  String? _cityError;
  String _submitError = '';
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickAndUploadPhoto() async {
    if (_uploadingPhoto) return;
    final store = context.read<AppStore>();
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
      final parts = picked.name.split('.');
      final ext = parts.length > 1 ? parts.last : 'jpg';
      await store.uploadPlayerAvatar(bytes: bytes, extension: ext);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitError = 'Could not upload photo: $e');
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _detectLocalCity() async {
    if (_detectingLocation) return;
    final store = context.read<AppStore>();
    setState(() {
      _detectingLocation = true;
      _cityError = null;
      _submitError = '';
    });
    try {
      final detected = await LocationService.detectCurrentLocation();
      if (!mounted) return;
      if (detected != null && detected.error == null && detected.hasCity) {
        setState(() {
          _city = detected.city!;
          _cityError = null;
        });
        await store.setUserLocation(
          lat: detected.lat,
          lng: detected.lng,
          city: detected.city,
        );
        store.toast('Detected local city: ${detected.city}');
      } else {
        setState(
          () => _cityError =
              detected?.error ?? 'Could not detect your local city.',
        );
      }
    } finally {
      if (mounted) setState(() => _detectingLocation = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final p = context.read<AppStore>().profile;
    final rawName = p.name.trim();
    _name = (rawName.isEmpty || rawName.toLowerCase() == 'player') ? '' : rawName;
    _city = _cities.contains(p.city) ? p.city : '';
    _position = _positions.contains(p.position) ? p.position : 'Midfielder';
    _format =
        (p.preferredFormat != null && _formats.contains(p.preferredFormat))
            ? p.preferredFormat!
            : '7v7';
    _bio = p.bio ?? '';
    _locale = const {'en', 'fr', 'ar'}.contains(p.locale) ? p.locale : 'en';
    _visibility = p.visibility == 'private' ? 'private' : 'public';
  }

  Future<void> _handleSave() async {
    if (_saving) return;
    final cleanName = _name.trim();
    final cleanCity = _city.trim();

    String? nameErr;
    String? cityErr;
    if (cleanName.length < 2) {
      nameErr = 'Enter your full name (at least 2 characters).';
    } else if (cleanName.length > 50) {
      nameErr = 'Name must be 50 characters or fewer.';
    }
    if (cleanCity.isEmpty) {
      cityErr = 'Select your city to discover nearby pitches.';
    }

    if (nameErr != null || cityErr != null) {
      setState(() {
        _nameError = nameErr;
        _cityError = cityErr;
        _submitError = '';
      });
      return;
    }

    setState(() {
      _saving = true;
      _nameError = null;
      _cityError = null;
      _submitError = '';
    });

    try {
      await context.read<AppStore>().completePlayerProfileSetup(
            displayName: cleanName,
            city: cleanCity,
            position: _position,
            preferredFormat: _format,
            bio: _bio,
            locale: _locale,
            visibility: _visibility,
          );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitError =
            'Could not save your profile right now. Check your connection and try again. ($e)';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final profile = store.profile;
    final previewName = _name.trim().isNotEmpty ? _name.trim() : 'Player';
    final cityChoices = [
      ..._cities,
      if (_city.trim().isNotEmpty && !_cities.contains(_city.trim()))
        _city.trim(),
    ];

    return Screen(
      animate: ScreenAnimation.screenIn,
      footer: Footer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_submitError.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _submitError,
                  style: const TextStyle(fontSize: 13, color: AppColors.bad),
                ),
              ),
            ],
            Semantics(
              button: true,
              label: 'Save player information and go to Home',
              child: PgButton(
                full: true,
                size: PgButtonSize.lg,
                iconRight: LucideIcons.arrowRight,
                loading: _saving,
                onPressed: _handleSave,
                child: const Text('Save & go to Home'),
              ),
            ),
          ],
        ),
      ),
      children: [
        Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.centerLeft,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Logo(size: 24),
              Text(
                'PLAYER SETUP',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.8,
                  color: AppColors.lime,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Complete your player profile',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      letterSpacing: -0.5,
                      color: AppColors.fg,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tell us who you are and where you play so we can tailor pitches and bookings for you.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  PgCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: _pickAndUploadPhoto,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Avatar(
                                name: previewName,
                                size: 60,
                                tone: AvatarTone.lime,
                                imageUrl: profile.avatarUrl,
                                imageBytes: store.localAvatarBytes,
                              ),
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: AppColors.lime,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.surface,
                                      width: 2,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: _uploadingPhoto
                                      ? const SizedBox(
                                          width: 11,
                                          height: 11,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.ink,
                                          ),
                                        )
                                      : const Icon(
                                          LucideIcons.camera,
                                          size: 12,
                                          color: AppColors.ink,
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                previewName,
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
                                profile.email.isNotEmpty
                                    ? profile.email
                                    : 'Clerk verified account',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              GestureDetector(
                                onTap: _pickAndUploadPhoto,
                                child: Text(
                                  _uploadingPhoto
                                      ? 'Uploading profile photo…'
                                      : 'Upload profile photo',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lime,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Field(
                    label: 'Full name *',
                    icon: LucideIcons.user,
                    placeholder: 'e.g. Youssef Benali',
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    maxLength: 50,
                    value: _name,
                    error: _nameError,
                    onChanged: (v) => setState(() {
                      _name = v;
                      _nameError = null;
                      _submitError = '';
                    }),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Expanded(
                        child: _SectionLabel(
                          title: 'City *',
                          subtitle: 'Used to find nearby pitches in Morocco',
                        ),
                      ),
                      const SizedBox(width: 8),
                      PgButton(
                        variant: PgButtonVariant.outline,
                        size: PgButtonSize.sm,
                        icon: LucideIcons.navigation,
                        loading: _detectingLocation,
                        onPressed: _detectLocalCity,
                        child: const Text('Use GPS'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in cityChoices)
                        _SelectChip(
                          label: c,
                          selected: _city == c,
                          onTap: () => setState(() {
                            _city = c;
                            _cityError = null;
                            _submitError = '';
                          }),
                        ),
                    ],
                  ),
                  if (_cityError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _cityError!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.bad,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const _SectionLabel(
                    title: 'Preferred pitch format',
                    subtitle: 'Saved to your match discovery preferences',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in _formats)
                        _SelectChip(
                          label: f,
                          selected: _format == f,
                          onTap: () => setState(() => _format = f),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const _SectionLabel(
                    title: 'Preferred position',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final pos in _positions)
                        _SelectChip(
                          label: pos,
                          selected: _position == pos,
                          onTap: () => setState(() => _position = pos),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  TextArea(
                    label: 'Short bio (optional)',
                    placeholder:
                        'e.g. Looking for 7v7 evening games in Casablanca.',
                    value: _bio,
                    rows: 3,
                    onChanged: (v) => setState(() {
                      _bio = v.length > 500 ? v.substring(0, 500) : v;
                    }),
                  ),
                  const SizedBox(height: 22),
                  const _SectionLabel(
                    title: 'App language',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final item in _locales)
                        _SelectChip(
                          label: item.$2,
                          selected: _locale == item.$1,
                          onTap: () => setState(() => _locale = item.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  PgCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.globe,
                          size: 18,
                          color: AppColors.lime,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Public player profile',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.fg,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Show your name on pitch reviews and player stats.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: _visibility == 'public',
                          activeThumbColor: AppColors.lime,
                          onChanged: (v) => setState(
                            () => _visibility = v ? 'public' : 'private',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.fg.withValues(alpha: 0.9),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}

class _SelectChip extends StatelessWidget {
  const _SelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.lime.withValues(alpha: 0.14)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.lime : AppColors.line,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? AppColors.lime : AppColors.fg,
            ),
          ),
        ),
      ),
    );
  }
}
