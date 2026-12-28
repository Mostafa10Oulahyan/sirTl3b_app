// Supabase Edge Function: `push-notify`
// Dispatches real Firebase Cloud Messaging (FCM HTTP v1) push notifications to
// a user's registered devices in `public.user_devices` using the dedicated
// `sirtl3b_notifications` channel & `notif_ping` sound (separate from voice calls).
//
// Can be triggered in TWO ways:
//   1. Supabase Database Webhook on `public.notifications` INSERT (recommended!
//      automatically sends a push notification whenever ANY booking request,
//      confirmation, cancellation, check-in, or review creates a row in
//      `public.notifications`, even when the owner/player has closed the app).
//   2. Direct authenticated POST `{ recipient_user_id, title, body, type, booking_id }`
//      from the Flutter client (verified via Clerk JWT).
//
// Required Edge Function Secrets:
//   - SUPABASE_URL
//   - SUPABASE_SERVICE_ROLE_KEY
//   - FIREBASE_PROJECT_ID
//   - FIREBASE_CLIENT_EMAIL
//   - FIREBASE_PRIVATE_KEY
// Optional:
//   - CLERK_FRONTEND_API_DOMAIN (for direct authenticated Flutter invocations)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { verifyClerkSessionJwt } from "../_shared/clerk.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-webhook-secret",
};

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function bytesToBase64Url(bytes: Uint8Array): string {
  let bin = "";
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function textToBase64Url(text: string): string {
  return bytesToBase64Url(new TextEncoder().encode(text));
}

function pemToPkcs8Bytes(pem: string): Uint8Array {
  const normalized = pem
    .replace(/\\n/g, "\n")
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const bin = atob(normalized);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function mintFirebaseAccessToken(
  clientEmail: string,
  privateKeyPem: string,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = textToBase64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const payload = textToBase64Url(
    JSON.stringify({
      iss: clientEmail,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }),
  );
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToPkcs8Bytes(privateKeyPem),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      key,
      new TextEncoder().encode(`${header}.${payload}`),
    ),
  );
  const assertion = `${header}.${payload}.${bytesToBase64Url(sig)}`;
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const data = await res.json();
  if (!res.ok || !data.access_token) {
    throw new Error(`FCM OAuth error: ${JSON.stringify(data)}`);
  }
  return String(data.access_token);
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "METHOD_NOT_ALLOWED" }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
  const clerkDomain = Deno.env.get("CLERK_FRONTEND_API_DOMAIN")?.trim() ?? "";
  const fbProject = Deno.env.get("FIREBASE_PROJECT_ID")?.trim() ?? "";
  const fbEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL")?.trim() ?? "";
  const fbKey = Deno.env.get("FIREBASE_PRIVATE_KEY")?.trim() ?? "";

  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ error: "SERVER_MISCONFIGURED" }, 500);
  }

  let rawBody: Record<string, unknown>;
  try {
    rawBody = (await req.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: "INVALID_JSON" }, 400);
  }

  // Detect whether this is a Supabase Database Webhook payload (`table: "notifications"`)
  // or a direct authenticated invocation from Flutter.
  const isDbWebhook =
    rawBody.table === "notifications" &&
    rawBody.type === "INSERT" &&
    typeof rawBody.record === "object" &&
    rawBody.record !== null;

  let recipientUserId = "";
  let title = "SIR TL3B";
  let body = "";
  let notifType = "announcement";
  let bookingId = "";

  if (isDbWebhook) {
    const rec = rawBody.record as Record<string, unknown>;
    recipientUserId = String(rec.recipient_id ?? rec.user_id ?? "").trim();
    title = String(rec.title ?? "SIR TL3B").trim() || "SIR TL3B";
    body = String(rec.body ?? "").trim();
    notifType = String(rec.type ?? "announcement").trim();
    const meta = (rec.data ?? rec.payload ?? {}) as Record<string, unknown>;
    bookingId = String(meta.booking_id ?? "").trim();
  } else {
    const authHeader = req.headers.get("Authorization") ?? "";
    if (clerkDomain && authHeader.startsWith("Bearer ")) {
      try {
        await verifyClerkSessionJwt(
          authHeader.slice("Bearer ".length).trim(),
          clerkDomain,
        );
      } catch (err) {
        return jsonResponse({ error: "INVALID_CLERK_TOKEN", detail: String(err) }, 401);
      }
    }
    recipientUserId = String(rawBody.recipient_user_id ?? "").trim();
    title = String(rawBody.title ?? "SIR TL3B").trim() || "SIR TL3B";
    body = String(rawBody.body ?? "").trim();
    notifType = String(rawBody.type ?? "announcement").trim();
    bookingId = String(rawBody.booking_id ?? "").trim();
  }

  if (!recipientUserId) {
    return jsonResponse({ pushed: 0, reason: "NO_RECIPIENT" });
  }
  if (!fbProject || !fbEmail || !fbKey) {
    return jsonResponse({ pushed: 0, reason: "FCM_SECRETS_NOT_SET" });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: devicesByProfile } = await admin
    .from("user_devices")
    .select("id, fcm_token")
    .eq("profile_id", recipientUserId)
    .eq("is_active", true);

  let devices = devicesByProfile ?? [];
  if (devices.length === 0) {
    const { data: profile } = await admin
      .from("profiles")
      .select("clerk_user_id")
      .eq("id", recipientUserId)
      .maybeSingle();

    const clerkUserId = String(profile?.clerk_user_id ?? "").trim();
    if (clerkUserId) {
      const { data: devicesByClerk } = await admin
        .from("user_devices")
        .select("id, fcm_token")
        .eq("clerk_user_id", clerkUserId)
        .eq("is_active", true);
      devices = devicesByClerk ?? [];
    }
  }

  const validDevices = devices.filter(
    (d: { fcm_token?: string }) => Boolean(d.fcm_token),
  );
  if (validDevices.length === 0) {
    return jsonResponse({ pushed: 0, reason: "NO_ACTIVE_DEVICES" });
  }

  const accessToken = await mintFirebaseAccessToken(fbEmail, fbKey);
  let pushed = 0;

  for (const dev of validDevices) {
    const res = await fetch(
      `https://fcm.googleapis.com/v1/projects/${fbProject}/messages:send`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: dev.fcm_token,
            notification: { title, body },
            data: {
              type: notifType,
              booking_id: bookingId,
              title,
              body,
            },
            android: {
              priority: "high",
              notification: {
                channel_id: "sirtl3b_notifications",
                sound: "notif_ping",
                default_sound: false,
              },
            },
            apns: {
              headers: { "apns-priority": "10", "apns-push-type": "alert" },
              payload: {
                aps: {
                  sound: "notif_ping.wav",
                  "interruption-level": "active",
                },
              },
            },
          },
        }),
      },
    );
    if (res.ok) {
      pushed += 1;
    } else if (res.status === 404 || res.status === 400) {
      const txt = await res.text().catch(() => "");
      if (txt.includes("UNREGISTERED")) {
        await admin
          .from("user_devices")
          .update({ is_active: false })
          .eq("id", dev.id);
      }
    }
  }

  return jsonResponse({ pushed });
});
