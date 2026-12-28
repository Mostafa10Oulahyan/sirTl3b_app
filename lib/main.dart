import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/auth/clerk_auth_service.dart';
import 'core/env/env.dart';
import 'core/notifications/fcm_service.dart';
import 'core/notifications/local_notification_service.dart';
import 'core/supabase/supabase_service.dart';
import 'data/models.dart';
import 'data/repositories/device_repository.dart';
import 'data/repositories/profile_repository.dart';
import 'data/repositories/supabase_marketplace_repository.dart';
import 'state/app_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Env.load();

  final clerkAuth = ClerkAuthService();
  await clerkAuth.initialize();
  await SupabaseService.initialize(clerkAuth: clerkAuth);

  final profileRepo = createDefaultProfileRepository(clerkAuth: clerkAuth);
  final deviceRepo = createDefaultDeviceRepository(
    profileRepository: profileRepo,
  );
  final fcmService = FcmService(deviceRepository: deviceRepo);
  await fcmService.initialize();
  await LocalNotificationService.instance.initialize();

  runApp(
    PlaygroundRoot(
      clerkAuth: clerkAuth,
      profileRepository: profileRepo,
      deviceRepository: deviceRepo,
      fcmService: fcmService,
    ),
  );
}

class PlaygroundRoot extends StatefulWidget {
  const PlaygroundRoot({
    super.key,
    this.store,
    this.clerkAuth,
    this.profileRepository,
    this.deviceRepository,
    this.fcmService,
  });

  final AppStore? store;
  final ClerkAuthService? clerkAuth;
  final ProfileRepository? profileRepository;
  final DeviceRepository? deviceRepository;
  final FcmService? fcmService;

  @override
  State<PlaygroundRoot> createState() => _PlaygroundRootState();
}

class _PlaygroundRootState extends State<PlaygroundRoot> {
  late final AppStore _store;
  late final ClerkAuthService _clerkAuth;
  late final ProfileRepository _profileRepo;
  late final DeviceRepository _deviceRepo;
  late final FcmService _fcmService;
  SupabaseMarketplaceRepository? _marketRepo;

  late final bool _ownsStore;
  late final bool _ownsClerk;
  late final bool _ownsFcm;

  @override
  void initState() {
    super.initState();
    _ownsStore = widget.store == null;
    _ownsClerk = widget.clerkAuth == null;
    _ownsFcm = widget.fcmService == null;

    _store = widget.store ?? AppStore();
    _clerkAuth = widget.clerkAuth ?? ClerkAuthService();
    _profileRepo = widget.profileRepository ??
        createDefaultProfileRepository(clerkAuth: _clerkAuth);
    _deviceRepo = widget.deviceRepository ??
        createDefaultDeviceRepository(profileRepository: _profileRepo);
    _fcmService = widget.fcmService ??
        FcmService(deviceRepository: _deviceRepo);
    if (SupabaseService.isInitialized && !Env.useMockData) {
      _marketRepo = SupabaseMarketplaceRepository(
        client: SupabaseService.client,
      );
    }

    _wireServices();
    unawaited(_store.restoreLocalPreferences());
    _clerkAuth.addListener(_onClerkAuthChanged);
    _restorePersistedSession();
  }

  void _onClerkAuthChanged() {
    if (!mounted) return;
    final user = _clerkAuth.user;
    if (user != null && user.canAccessApp && !_store.flags.playerAuthed) {
      _restorePersistedSession();
    } else if (user == null && _store.flags.playerAuthed) {
      _store.clearSessionData();
    }
  }

  void _restorePersistedSession() {
    final user = _clerkAuth.user;
    if (user == null || !user.canAccessApp) return;

    _store.setProfile(
      _store.profile.copyWith(
        clerkUserId: user.clerkUserId,
        username: user.username,
        avatarUrl: user.avatarUrl,
        name: user.displayName ?? _store.profile.name,
        email: user.email ?? _store.profile.email,
        emailVerified: user.emailVerified,
      ),
    );
    _store.setFlag(playerAuthed: true);

    // Sync profile and bind FCM token in background without blocking startup.
    unawaited(_clerkAuth.onAuthenticatedSync?.call(user));
  }

  void _wireServices() {
    _fcmService.onForegroundNotification = (payload) {
      if (payload.notificationType == 'incoming_call') {
        unawaited(
          LocalNotificationService.instance.showIncomingCallNotification(
            callId: payload.data['call_id'] ?? payload.messageId,
            callerName: payload.data['caller_name'] ?? payload.title,
            pitchName: payload.body.isNotEmpty ? payload.body : 'SIR TL3B',
          ),
        );
      } else {
        unawaited(
          LocalNotificationService.instance.showGeneralNotification(
            uniqueId: payload.messageId,
            title: payload.title,
            body: payload.body,
            payload: payload.entityId,
          ),
        );
      }
      _store.toast('${payload.title}: ${payload.body}', ToastTone.info);
    };

    _fcmService.onNavigateFromNotificationTap = (targetRoute, payload) {
      if (targetRoute == 'disputes') {
        _store.go(Role.player, 'bookings');
      } else if (targetRoute == 'workspaces') {
        _store.go(Role.owner, 'dashboard');
      } else {
        _store.go(Role.player, targetRoute);
      }
    };

    _clerkAuth.onAuthenticatedSync = (user) async {
      try {
        final synced = await _profileRepo.syncAuthenticatedClerkUser(
          user,
          // Pass null so existing user language in `public.profiles.locale`
          // is never overwritten back to the default locale on page reload.
          locale: null,
        );
        _store.setProfile(
          _store.profile.copyWith(
            clerkUserId: user.clerkUserId,
            username: synced.username ?? user.username,
            avatarUrl: synced.avatarUrl ?? user.avatarUrl,
            name: synced.displayName ?? user.displayName ?? _store.profile.name,
            email: synced.email ?? user.email ?? _store.profile.email,
            emailVerified: synced.emailVerified,
          ),
        );
      } catch (_) {
        _store.setProfile(
          _store.profile.copyWith(
            clerkUserId: user.clerkUserId,
            username: user.username,
            avatarUrl: user.avatarUrl,
            name: user.displayName ?? _store.profile.name,
            email: user.email ?? _store.profile.email,
            emailVerified: user.emailVerified,
          ),
        );
      }

      if (user.canAccessApp) {
        if (_marketRepo != null) {
          unawaited(_store.loadFromSupabase(_marketRepo!));
        }
        try {
          await _fcmService.bindAuthenticatedUser(user);
        } catch (_) {
          // Push permission denial or simulator unavailability must never block sign-in.
        }
      }
    };

    _clerkAuth.onBeforeSignOut = (user) async {
      _store.clearSessionData();
      try {
        await _fcmService.unbindOnSignOut(user);
      } catch (_) {}
    };

    _store.onSyncProfileToClerk = (displayName, username) async {
      await _clerkAuth.updateProfile(
        displayName: displayName,
        username: username,
      );
    };

    _store.onSyncAvatarToClerk = (bytes, extension) async {
      await _clerkAuth.updateAvatar(bytes: bytes, extension: extension);
    };

    _store.onVerifyClerkSessionAlive = () => _clerkAuth.verifySessionAlive();

    _store.onAccountRemovedExternally = ({required bool fromSupabase}) async {
      if (fromSupabase) {
        // Profile was removed in Supabase -> also delete the user in Clerk & sign out.
        await _clerkAuth.deleteAccount();
        _store.clearSessionData();
        _store.toast(
          'Profile deleted in Supabase · removed from Clerk & signed out',
          ToastTone.info,
        );
      } else {
        // User was deleted in Clerk Dashboard -> sign out & clear session.
        await _clerkAuth.signOut();
        _store.clearSessionData();
        _store.toast(
          'Account deleted in Clerk · signed out',
          ToastTone.info,
        );
      }
    };
  }

  @override
  void dispose() {
    _clerkAuth.removeListener(_onClerkAuthChanged);
    if (_ownsFcm) _fcmService.dispose();
    if (_ownsClerk) _clerkAuth.dispose();
    if (_ownsStore) _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppStore>.value(value: _store),
        ChangeNotifierProvider<ClerkAuthService>.value(value: _clerkAuth),
        Provider<ProfileRepository>.value(value: _profileRepo),
        Provider<DeviceRepository>.value(value: _deviceRepo),
        ChangeNotifierProvider<FcmService>.value(value: _fcmService),
        Provider<SupabaseMarketplaceRepository?>.value(value: _marketRepo),
      ],
      child: const PlaygroundApp(),
    );
  }
}
