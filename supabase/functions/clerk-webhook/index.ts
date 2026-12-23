// Supabase Edge Function: `clerk-webhook`
// Responsibilities:
//   1. Cryptographically verifies Clerk Svix webhook signatures (`CLERK_WEBHOOK_SIGNING_SECRET`).
//   2. Deduplicates webhook deliveries idempotently in `public.clerk_webhook_events` (`svix_id` PK).
//   3. Synchronizes Clerk user lifecycle events (`user.created`, `user.updated`, `user.deleted`) into
//      `public.profiles` via `public.sync_clerk_user` / `public.deactivate_clerk_user`.
//   Note: Phone numbers and SMS delivery are NOT used in SIR TL3B.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { verifySvixWebhook } from "../_shared/svix.ts";
import { ClerkUserPayload, extractClerkProfile } from "../_shared/clerk.ts";

interface ClerkWebhookEnvelope {
  type: string;
  data: Record<string, unknown>;
}

function sanitizeEventPayload(
  type: string,
  data: Record<string, unknown>,
): Record<string, unknown> {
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

  const signingSecret =
    Deno.env.get("CLERK_WEBHOOK_SIGNING_SECRET")?.trim() ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey =
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";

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
    const code =
      err instanceof Error ? err.message : "SVIX_VERIFICATION_FAILED";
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
  const clerkUserId = (eventData.user_id ?? eventData.id ?? null) as
    | string
    | null;

  // Idempotency check: if this `svix_id` was already processed, return 200 OK immediately without re-running!
  const { data: existing } = await supabase
    .from("clerk_webhook_events")
    .select("svix_id, status")
    .eq("svix_id", verified.svixId)
    .maybeSingle();

  if (
    existing &&
    (existing.status === "processed" || existing.status === "ignored")
  ) {
    return new Response(
      JSON.stringify({
        ok: true,
        duplicate: true,
        svix_id: verified.svixId,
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
    let finalStatus: "processed" | "ignored" = "processed";

    if (eventType === "user.created" || eventType === "user.updated") {
      const normalized = extractClerkProfile(
        eventData as unknown as ClerkUserPayload,
      );
      const { error: syncError } = await supabase.rpc("sync_clerk_user", {
        p_clerk_user_id: normalized.clerkUserId,
        p_email: normalized.email,
        p_email_verified_at: normalized.emailVerifiedAt,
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
        const { error: deleteError } = await supabase.rpc(
          "delete_clerk_user",
          {
            p_clerk_user_id: deletedId,
            p_reason: "clerk_user_deleted_webhook",
          },
        );
        if (deleteError) {
          throw new Error(`DELETE_CLERK_USER_FAILED: ${deleteError.message}`);
        }
      }
    } else {
      finalStatus = "ignored";
    }

    await supabase
      .from("clerk_webhook_events")
      .update({
        status: finalStatus,
        error_message: null,
        processed_at: new Date().toISOString(),
      })
      .eq("svix_id", verified.svixId);

    return new Response(
      JSON.stringify({
        ok: true,
        event_type: eventType,
        status: finalStatus,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  } catch (err) {
    const message =
      err instanceof Error ? err.message : "WEBHOOK_PROCESSING_ERROR";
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
