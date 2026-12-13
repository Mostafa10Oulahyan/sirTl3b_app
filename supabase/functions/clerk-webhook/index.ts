// Supabase Edge Function: `clerk-webhook`
// Responsibilities:
//   1. Cryptographically verifies Clerk Svix webhook signatures (`CLERK_WEBHOOK_SIGNING_SECRET`).
//   2. Deduplicates webhook deliveries idempotently in `public.clerk_webhook_events` (`svix_id` PK).
//   3. Handles Clerk's official custom SMS delivery webhook (`sms.created`) by delivering the Clerk-generated
//      OTP message via Twilio Programmable Messaging REST API (`TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`,
//      and `TWILIO_MESSAGING_SERVICE_SID` or `TWILIO_PHONE_NUMBER`). Raw OTP text is NEVER persisted in the DB!
//   4. Synchronizes Clerk user lifecycle events (`user.created`, `user.updated`, `user.deleted`) into
//      `public.profiles` via `public.sync_clerk_user` / `public.deactivate_clerk_user`.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { verifySvixWebhook } from "../_shared/svix.ts";
import { ClerkUserPayload, extractClerkProfile } from "../_shared/clerk.ts";

interface ClerkWebhookEnvelope {
  type: string;
  data: Record<string, unknown>;
}

interface ClerkSmsCreatedData {
  id: string;
  to_phone_number: string;
  phone_number_id?: string | null;
  user_id?: string | null;
  message: string;
  slug?: string | null;
  status?: string | null;
}

const E164_RE = /^\+[1-9][0-9]{7,14}$/;

async function sendTwilioSms(toPhoneNumber: string, messageBody: string): Promise<string> {
  const accountSid = Deno.env.get("TWILIO_ACCOUNT_SID")?.trim() ?? "";
  const authToken = Deno.env.get("TWILIO_AUTH_TOKEN")?.trim() ?? "";
  const messagingServiceSid = Deno.env.get("TWILIO_MESSAGING_SERVICE_SID")?.trim() ?? "";
  const fromPhone = Deno.env.get("TWILIO_PHONE_NUMBER")?.trim() ?? "";

  if (!accountSid || !authToken || (!messagingServiceSid && !fromPhone)) {
    throw new Error("TWILIO_CONFIG_MISSING");
  }
  if (!E164_RE.test(toPhoneNumber)) {
    throw new Error("INVALID_E164_RECIPIENT");
  }

  const form = new URLSearchParams();
  form.set("To", toPhoneNumber);
  form.set("Body", messageBody);
  if (messagingServiceSid) {
    form.set("MessagingServiceSid", messagingServiceSid);
  } else {
    form.set("From", fromPhone);
  }

  const basicAuth = btoa(`${accountSid}:${authToken}`);
  const resp = await fetch(
    `https://api.twilio.com/2010-04-01/Accounts/${encodeURIComponent(accountSid)}/Messages.json`,
    {
      method: "POST",
      headers: {
        Authorization: `Basic ${basicAuth}`,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: form.toString(),
    },
  );

  const json = (await resp.json()) as { sid?: string; message?: string; code?: number };
  if (!resp.ok || !json.sid) {
    throw new Error(`TWILIO_SEND_FAILED_${resp.status}_${json.code ?? "UNKNOWN"}`);
  }
  return json.sid;
}

function sanitizeEventPayload(type: string, data: Record<string, unknown>): Record<string, unknown> {
  if (type === "sms.created") {
    // SECURITY: Never store raw OTP message text in the database!
    return {
      id: data.id ?? null,
      to_phone_number: data.to_phone_number ?? null,
      phone_number_id: data.phone_number_id ?? null,
      user_id: data.user_id ?? null,
      slug: data.slug ?? null,
      message_redacted: true,
    };
  }
  return {
    id: data.id ?? null,
    type,
  };
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "METHOD_NOT_ALLOWED" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const signingSecret = Deno.env.get("CLERK_WEBHOOK_SIGNING_SECRET")?.trim() ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";

  if (!signingSecret || !supabaseUrl || !serviceRoleKey) {
    return new Response(JSON.stringify({ error: "SERVER_MISCONFIGURED" }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  const rawBody = await req.text();
  let verified;
  try {
    verified = await verifySvixWebhook<ClerkWebhookEnvelope>(
      rawBody,
      req.headers,
      signingSecret,
    );
  } catch (err) {
    const code = err instanceof Error ? err.message : "SVIX_VERIFICATION_FAILED";
    return new Response(JSON.stringify({ error: code }), {
      status: 401,
      headers: { "Content-Type": "application/json" },
    });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const eventType = verified.payload.type;
  const eventData = verified.payload.data ?? {};
  const clerkUserId = (eventData.user_id ?? eventData.id ?? null) as string | null;

  // Idempotency check: if this `svix_id` was already processed, return 200 OK immediately without re-running!
  const { data: existing } = await supabase
    .from("clerk_webhook_events")
    .select("svix_id, status, delivery_sid")
    .eq("svix_id", verified.svixId)
    .maybeSingle();

  if (existing && (existing.status === "processed" || existing.status === "ignored")) {
    return new Response(
      JSON.stringify({
        ok: true,
        duplicate: true,
        svix_id: verified.svixId,
        delivery_sid: existing.delivery_sid,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  }

  await supabase.from("clerk_webhook_events").upsert({
    svix_id: verified.svixId,
    event_type: eventType,
    clerk_user_id: clerkUserId,
    status: "processing",
    payload: sanitizeEventPayload(eventType, eventData),
  });

  try {
    let deliverySid: string | null = null;
    let finalStatus: "processed" | "ignored" = "processed";

    if (eventType === "sms.created") {
      const sms = eventData as unknown as ClerkSmsCreatedData;
      if (!sms.to_phone_number || !sms.message) {
        throw new Error("INVALID_SMS_EVENT_PAYLOAD");
      }
      deliverySid = await sendTwilioSms(sms.to_phone_number.trim(), sms.message);
    } else if (eventType === "user.created" || eventType === "user.updated") {
      const normalized = extractClerkProfile(eventData as unknown as ClerkUserPayload);
      const { error: syncError } = await supabase.rpc("sync_clerk_user", {
        p_clerk_user_id: normalized.clerkUserId,
        p_email: normalized.email,
        p_email_verified_at: normalized.emailVerifiedAt,
        p_phone_number: normalized.phoneNumber,
        p_phone_verified_at: normalized.phoneVerifiedAt,
        p_display_name: normalized.displayName,
        p_username: normalized.username,
        p_avatar_url: normalized.avatarUrl,
        p_locale: normalized.locale,
      });
      if (syncError) {
        throw new Error(`SYNC_CLERK_USER_FAILED: ${syncError.message}`);
      }
    } else if (eventType === "user.deleted") {
      const deletedId = (eventData.id as string | undefined)?.trim();
      if (deletedId) {
        const { error: deactError } = await supabase.rpc("deactivate_clerk_user", {
          p_clerk_user_id: deletedId,
          p_reason: "clerk_user_deleted_webhook",
        });
        if (deactError) {
          throw new Error(`DEACTIVATE_CLERK_USER_FAILED: ${deactError.message}`);
        }
      }
    } else {
      finalStatus = "ignored";
    }

    await supabase
      .from("clerk_webhook_events")
      .update({
        status: finalStatus,
        delivery_sid: deliverySid,
        error_message: null,
        processed_at: new Date().toISOString(),
      })
      .eq("svix_id", verified.svixId);

    return new Response(
      JSON.stringify({
        ok: true,
        event_type: eventType,
        status: finalStatus,
        delivery_sid: deliverySid,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  } catch (err) {
    const message = err instanceof Error ? err.message : "WEBHOOK_PROCESSING_ERROR";
    await supabase
      .from("clerk_webhook_events")
      .update({
        status: "failed",
        error_message: message.slice(0, 500),
      })
      .eq("svix_id", verified.svixId);

    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
