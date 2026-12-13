# SIR TL3B — Flutter Application (`sirtl3b_app`)

Flutter mobile & web client for **SIR TL3B**, Morocco's multi-tenant football pitch booking marketplace (`MAD` · `Africa/Casablanca` · `EN / FR / AR`).

For complete architecture, Clerk + Twilio SMS OTP setup, Supabase PostgreSQL migrations, Edge Functions, and Firebase Cloud Messaging (FCM) instructions, see the root [**README.md**](../README.md).

## Quick Commands

```bash
# Copy public environment templates
cp .env.example .env
for f in env/*.env.example; do cp "$f" "${f%.example}"; done

# Install dependencies
flutter pub get

# Static analysis & full test suite (mock Clerk & FCM; zero real SMS sent)
dart analyze
flutter test

# Build Web or iOS Simulator
flutter build web
flutter build ios --simulator --debug
```

## Architecture Summary

- **Authentication:** Clerk (`lib/core/auth/clerk_auth_service.dart`) — Email/Password, Email OTP, Google OAuth, and E.164 Phone OTP (`+212...` and international) with 2×2 contact verification gate (`emailVerified || phoneVerified`).
- **SMS Delivery:** Twilio via Clerk's Svix-signed `sms.created` webhook (`supabase/functions/clerk-webhook/index.ts`).
- **Database & Storage:** Supabase PostgreSQL + PostGIS with Clerk Third-Party Auth JWT forwarding (`lib/core/supabase/supabase_service.dart`) and safe additive migration (`supabase/migrations/20261213000100_clerk_twilio_fcm_architecture.sql`).
- **Push Notifications ONLY:** Firebase Cloud Messaging (`lib/core/notifications/fcm_service.dart` + `supabase/functions/fcm-send/index.ts`).
