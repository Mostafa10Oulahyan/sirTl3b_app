# SIR TL3B (`sirtl3b_app`)

Flutter client for the **SIR TL3B** multi-tenant football pitch booking marketplace (Morocco — MAD, Africa/Casablanca, EN/FR/AR), including arrival **QR + PIN check-in**, **attendance no-show disputes**, **fair player reliability**, and **multi-tenant workspace switching**.

## Environment configuration (`.env`)

Configuration is split into feature-scoped `.env` files loaded by [`Env`](lib/core/env/env.dart) with safe defaults so the app runs offline with mock data out of the box. Copy the `*.env.example` files when setting up a new environment:

| File | Bundled in app | Purpose |
|---|---|---|
| `.env` | Yes | Core app flags (`APP_ENV`, `APP_NAME`, locale/timezone/currency defaults, `USE_MOCK_DATA`, `SHOW_ROLE_SWITCHER`). |
| `env/supabase.env` | Yes | Supabase project URL, anon/publishable key, and Storage bucket names (`pitch-images`, `avatars`, `tenant-assets`). **Never** put `service_role` here. |
| `env/auth.env` | Yes | Sign-in provider flags (Phone OTP, Email OTP, Google OAuth), client IDs, Edge Function names, OTP timing, and OAuth redirect URL. |
| `env/maps.env` | Yes | Google Maps API key, default Casablanca map center, and default search radius. |
| `env/booking.env` | Yes | Client UI defaults mirroring DB rules (slot interval, booking duration limits, hold duration, horizon days). |
| `env/payments.env` | Yes | Online payment feature flag, provider name, public key, and return URL. |
| `env/notifications.env` | Yes | Push notification feature flag and provider IDs (FCM / OneSignal). |
| `supabase/functions/.env.example` | **No (server-only)** | Reference for Supabase Edge Functions (`SUPABASE_SERVICE_ROLE_KEY`, TextBee SMS credentials, `PAYMENT_WEBHOOK_SECRET`). Never ship in the Flutter app. |
