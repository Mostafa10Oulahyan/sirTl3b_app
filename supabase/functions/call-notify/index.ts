// Supabase Edge Function: `call-notify`
// Dispatches a high-priority Firebase Cloud Messaging (FCM HTTP v1) incoming-call
// push notification to the callee's registered devices in `public.user_devices`.
//
// SECURITY:
//   * Verifies caller's Clerk session JWT (`verifyClerkSessionJwt`).
//   * Verifies `call_id` exists in `public.booking_call_sessions`, is currently
//     `ringing`, and belongs to the authenticated caller.
//   * Never exposes FCM tokens or Firebase service-account credentials to Flutter.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { verifyClerkSessionJwt } from "../_shared/clerk.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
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

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    return jsonResponse({ error: "NOT_AUTHENTICATED" }, 401);
  }

  const clerkDomain = Deno.env.get("CLERK_FRONTEND_API_DOMAIN")?.trim() ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
  const fbProject = Deno.env.get("FIREBASE_PROJECT_ID")?.trim() ?? "";
  const fbEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL")?.trim() ?? "";
  const fbKey = Deno.env.get("FIREBASE_PRIVATE_KEY")?.trim() ?? "";

  if (!clerkDomain || !supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ error: "SERVER_MISCONFIGURED" }, 500);
  }

  let clerkUserId: string;
  try {
    const verified = await verifyClerkSessionJwt(
      authHeader.slice("Bearer ".length).trim(),
      clerkDomain,
    );
    clerkUserId = verified.sub;
  } catch (err) {
    return jsonResponse({ error: "INVALID_CLERK_TOKEN", detail: String(err) }, 401);
  }

  let body: { call_id?: string };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "INVALID_JSON" }, 400);
  }
  const callId = (body.call_id ?? "").trim();
  if (!callId) return jsonResponse({ error: "CALL_ID_REQUIRED" }, 400);

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: callerProfile } = await admin
    .from("profiles")
    .select("id, display_name")
    .eq("clerk_user_id", clerkUserId)
    .maybeSingle();

  if (!callerProfile) return jsonResponse({ error: "PROFILE_NOT_FOUND" }, 404);

  const { data: session } = await admin
    .from("booking_call_sessions")
    .select("id, booking_id, caller_id, callee_id, caller_role, status")
    .eq("id", callId)
    .maybeSingle();

  if (!session || session.caller_id !== callerProfile.id || session.status !== "ringing") {
    return jsonResponse({ error: "FORBIDDEN_OR_NOT_RINGING" }, 403);
  }

  const { data: calleeProfile } = await admin
    .from("profiles")
    .select("clerk_user_id")
    .eq("id", session.callee_id)
    .maybeSingle();

  if (!calleeProfile?.clerk_user_id || !fbProject || !fbEmail || !fbKey) {
    return jsonResponse({ pushed: 0, reason: "FCM_NOT_CONFIGURED_OR_NO_DEVICES" });
  }

  const { data: devices } = await admin
    .from("user_devices")
    .select("fcm_token")
    .eq("clerk_user_id", calleeProfile.clerk_user_id)
    .eq("is_active", true);

  const tokens = (devices ?? [])
    .map((d: { fcm_token?: string }) => d.fcm_token)
    .filter((t): t is string => Boolean(t));

  if (tokens.length === 0) {
    return jsonResponse({ pushed: 0 });
  }

  const accessToken = await mintFirebaseAccessToken(fbEmail, fbKey);
  const callerName = callerProfile.display_name || "SIR TL3B";
  let pushed = 0;

  for (const token of tokens) {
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
            token,
            notification: {
              title: `Incoming voice call · ${callerName}`,
              body: "Tap to answer your SIR TL3B booking call",
            },
            data: {
              type: "incoming_call",
              call_id: String(session.id),
              booking_id: String(session.booking_id),
              caller_name: callerName,
              caller_role: String(session.caller_role),
            },
            android: {
              priority: "high",
              notification: {
                channel_id: "sirtl3b_calls",
                sound: "call_ringtone",
                default_sound: false,
                notification_priority: "PRIORITY_MAX",
              },
            },
            apns: {
              headers: { "apns-priority": "10", "apns-push-type": "alert" },
              payload: {
                aps: {
                  sound: "call_ringtone.wav",
                  "interruption-level": "time-sensitive",
                },
              },
            },
          },
        }),
      },
    );
    if (res.ok) pushed += 1;
  }

  return jsonResponse({ pushed });
});
