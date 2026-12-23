# SIR TL3B — Flutter Application (`sirtl3b_app`)

Flutter mobile & web client for **SIR TL3B**, Morocco's multi-tenant football pitch booking marketplace (`MAD` · `Africa/Casablanca` · `EN / FR / AR`).

For complete architecture, Clerk authentication setup, Supabase PostgreSQL migrations, Edge Functions, and Firebase Cloud Messaging (FCM) instructions, see the root [**README.md**](../README.md).

## Quick Commands

```bash
# Copy public environment templates
cp .env.example .env
for f in env/*.env.example; do cp "$f" "${f%.example}"; done

# Install dependencies
flutter pub get

# Static analysis & full test suite
flutter analyze
flutter test

# Build Web or iOS Simulator
flutter build web
flutter build ios --simulator --debug
```

## Architecture Summary

- **Authentication (Clerk Only):** `lib/core/auth/clerk_auth_service.dart` — Email/Password, Google OAuth, and Clerk Email Verification. Phone numbers, SMS, OTP, Firebase Phone Auth, and Twilio are **not** collected, stored, or used anywhere.
- **Database & Storage:** Supabase PostgreSQL + PostGIS with Clerk Third-Party Auth JWT forwarding (`lib/core/supabase/supabase_service.dart`) and versioned migrations in `supabase/migrations/`.
- **Push Notifications ONLY:** Firebase Cloud Messaging (`lib/core/notifications/fcm_service.dart` + `supabase/functions/fcm-send/index.ts`).
