import 'clerk_auth_service.dart';

/// On native platforms (Android, iOS, Desktop, VM tests), Clerk communicates via
/// `LiveClerkSdkBackend` (`package:clerk_auth` with native Bearer auth).
ClerkAuthBackend createPlatformLiveClerkBackend({
  required String publishableKey,
  required String frontendApiDomain,
}) {
  return LiveClerkSdkBackend(publishableKey: publishableKey);
}
