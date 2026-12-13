// Supabase Edge Function: `fcm-send`
// Server-side Firebase Cloud Messaging (FCM HTTP v1 API) push worker.
//
// Responsibilities:
//   * Authenticates internal cron/service invocations via `SUPABASE_SERVICE_ROLE_KEY`.
//   * Mints a short-lived Google OAuth2 access token using WebCrypto RS256 from
//     `FIREBASE_CLIENT_EMAIL` and `FIREBASE_PRIVATE_KEY` (never exposed to Flutter!).
//   * Reads unprocessed domain events from `public.notification_events` (`processed_at IS NULL`),
//     resolves fanned-out `public.notifications` recipients + active `public.user_devices`,
//     checks `public.notification_preferences` (`channel = 'push'`), and dispatches via FCM HTTP v1.
//   * Automatically deactivates stale/invalid tokens (`UNREGISTERED`, `INVALID_ARGUMENT`) via
//     `public.deactivate_fcm_token`.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

function bytesToBase64Url(bytes: Uint8Array): string {
  let bin = "";
  for (let i = 0; i < bytes.length; i++) {
    bin += String.fromCharCode(bytes[i]);
  }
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
  for (let i = 0; i < bin.length; i++) {
    out[i] = bin.charCodeAt(i);
  }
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

  const unsigned = `${header}.${payload}`;
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      key,
      new TextEncoder().encode(unsigned),
    ),
  );
  const assertion = `${unsigned}.${bytesToBase64Url(signature)}`;

  const form = new URLSearchParams();
  form.set("grant_type", "urn:ietf:params:oauth:grant-type:jwt-bearer");
  form.set("assertion", assertion);

  const resp = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: form.toString(),
  });
  const json = (await resp.json()) as { access_token?: string; error?: string };
  if (!resp.ok || !json.access_token) {
    throw new Error(`FCM_OAUTH_FAILED_${resp.status}_${json.error ?? "UNKNOWN"}`);
  }
  return json.access_token;
}

interface FcmSendResult {
  sent: boolean;
  shouldDeactivate: boolean;
  error?: string;
}

async function sendFcmV1Message(
  projectId: string,
  accessToken: string,
  fcmToken: string,
  title: string,
  body: string,
  data: Record<string, string>,
): Promise<FcmSendResult> {
  const resp = await fetch(
    `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: fcmToken,
          notification: { title, body },
          data,
          android: {
            priority: "HIGH",
            notification: { channel_id: "sirtl3b_bookings" },
          },
          apns: {
            payload: {
              aps: { sound: "default", badge: 1 },
            },
          },
        },
      }),
    },
  );

  if (resp.ok) {
    return { sent: true, shouldDeactivate: false };
  }

  const errJson = (await resp.json().catch(() => ({}))) as {
    error?: {
      status?: string;
      details?: Array<{ errorCode?: string }>;
      message?: string;
    };
  };
  const fcmCode =
    errJson.error?.details?.find((d) => Boolean(d.errorCode))?.errorCode ??
    errJson.error?.status ??
    "FCM_SEND_ERROR";

  const shouldDeactivate = fcmCode === "UNREGISTERED" ||
    fcmCode === "INVALID_ARGUMENT";
  return {
    sent: false,
    shouldDeactivate,
    error: fcmCode,
  };
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "METHOD_NOT_ALLOWED" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
  const firebaseProjectId = Deno.env.get("FIREBASE_PROJECT_ID")?.trim() ?? "";
  const firebaseClientEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL")?.trim() ?? "";
  const firebasePrivateKey = Deno.env.get("FIREBASE_PRIVATE_KEY")?.trim() ?? "";

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!serviceRoleKey || authHeader !== `Bearer ${serviceRoleKey}`) {
    return new Response(JSON.stringify({ error: "FORBIDDEN" }), {
      status: 403,
      headers: { "Content-Type": "application/json" },
    });
  }

  if (
    !supabaseUrl || !firebaseProjectId || !firebaseClientEmail ||
    !firebasePrivateKey
  ) {
    return new Response(JSON.stringify({ error: "FCM_SERVER_MISCONFIGURED" }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: events, error: eventsErr } = await supabase
    .from("notification_events")
    .select("id, event_type, tenant_id, entity_type, entity_id, payload")
    .is("processed_at", null)
    .order("created_at", { ascending: true })
    .limit(50);

  if (eventsErr) {
    return new Response(JSON.stringify({ error: eventsErr.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  if (!events || events.length === 0) {
    return new Response(
      JSON.stringify({ ok: true, processed_events: 0, sent_messages: 0 }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  }

  const fcmAccessToken = await mintFirebaseAccessToken(
    firebaseClientEmail,
    firebasePrivateKey,
  );

  let sentCount = 0;
  let deactivatedCount = 0;

  for (const ev of events) {
    const { data: inboxRows } = await supabase
      .from("notifications")
      .select("id, recipient_id, type, title, body, data")
      .eq("event_id", ev.id);

    for (const notif of inboxRows ?? []) {
      const { data: pref } = await supabase
        .from("notification_preferences")
        .select("is_enabled")
        .eq("user_id", notif.recipient_id)
        .eq("notification_type", notif.type)
        .eq("channel", "push")
        .maybeSingle();

      if (pref && pref.is_enabled === false) {
        continue;
      }

      const { data: devices } = await supabase
        .from("user_devices")
        .select("fcm_token")
        .eq("profile_id", notif.recipient_id)
        .eq("is_active", true);

      const dataMap: Record<string, string> = {
        notification_id: String(notif.id),
        type: String(notif.type),
        entity_type: String(ev.entity_type ?? ""),
        entity_id: String(ev.entity_id ?? ""),
      };
      if (notif.data && typeof notif.data === "object") {
        for (const [k, v] of Object.entries(notif.data as Record<string, unknown>)) {
          if (v !== null && v !== undefined) {
            dataMap[k] = String(v);
          }
        }
      }

      for (const dev of devices ?? []) {
        const res = await sendFcmV1Message(
          firebaseProjectId,
          fcmAccessToken,
          dev.fcm_token,
          notif.title ?? "SIR TL3B",
          notif.body ?? "",
          dataMap,
        );
        if (res.sent) {
          sentCount += 1;
        } else if (res.shouldDeactivate) {
          deactivatedCount += 1;
          await supabase.rpc("deactivate_fcm_token", {
            p_fcm_token: dev.fcm_token,
          });
        }
      }
    }

    await supabase
      .from("notification_events")
      .update({ processed_at: new Date().toISOString() })
      .eq("id", ev.id);
  }

  return new Response(
    JSON.stringify({
      ok: true,
      processed_events: events.length,
      sent_messages: sentCount,
      deactivated_tokens: deactivatedCount,
    }),
    { status: 200, headers: { "Content-Type": "application/json" } },
  );
});
