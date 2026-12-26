import 'dart:io';
import 'dart:typed_data';

import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:path_provider/path_provider.dart';

import 'clerk_auth_service.dart';

/// On native platforms (Android, iOS, Desktop, VM tests), Clerk communicates via
/// `LiveClerkSdkBackend` (`package:clerk_auth` with native Bearer auth).
ClerkAuthBackend createPlatformLiveClerkBackend({
  required String publishableKey,
  required String frontendApiDomain,
}) {
  return LiveClerkSdkBackend(publishableKey: publishableKey);
}

/// Uploads a user's avatar image directly to Clerk via `package:clerk_auth` on iOS/Android.
Future<void> uploadNativeClerkAvatarFile(
  clerk.Auth auth,
  Uint8List bytes,
  String mimeType,
) async {
  if (bytes.isEmpty) return;
  final ext = mimeType.contains('png')
      ? 'png'
      : mimeType.contains('webp')
          ? 'webp'
          : 'jpg';
  final tmpDir = await getTemporaryDirectory();
  final file = File(
    '${tmpDir.path}${Platform.pathSeparator}clerk_avatar_${DateTime.now().millisecondsSinceEpoch}.$ext',
  );
  await file.writeAsBytes(bytes, flush: true);
  try {
    await auth.updateUserImage(file);
  } finally {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}

/// Removes any legacy `clerk_sdk.json` cache file written by `DefaultPersistor`
/// on iOS/Android so sign-out leaves zero persisted Clerk credentials on disk.
Future<void> clearNativeClerkCacheFiles() async {
  try {
    final docsDir = await getApplicationDocumentsDirectory();
    final legacyFile =
        File('${docsDir.path}${Platform.pathSeparator}clerk_sdk.json');
    if (await legacyFile.exists()) {
      await legacyFile.delete();
    }
  } catch (_) {}
}
