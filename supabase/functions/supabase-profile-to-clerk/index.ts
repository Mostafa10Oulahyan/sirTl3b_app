// Supabase Edge Function: `supabase-profile-to-clerk`
// Triggered by Supabase Database Webhooks on `public.profiles` and
// `public.player_profiles` so deleting or editing a row directly in Supabase
// Table Editor automatically synchronizes to Clerk (even when the app is closed).
//
// Required Edge Function Secrets:
//   - CLERK_SECRET_KEY
//   - SUPABASE_URL
//   - SUPABASE_SERVICE_ROLE_KEY
// Optional Secret:
//   - SUPABASE_WEBHOOK_SECRET (if set, pass `x-webhook-secret` header in Database Webhook)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

interface DbWebhookPayload {
  type: "INSERT" | "UPDATE" | "DELETE";
  table: string;
  schema: string;
  record?: Record<string, unknown> | null;
  old_record?: Record<string, unknown> | null;
}

const jsonHeaders = { "Content-Type": "application/json" };

async function deleteClerkUser(clerkUserId: string, secretKey: string) {
  const resp = await fetch(
    `https://api.clerk.com/v1/users/${encodeURIComponent(clerkUserId)}`,
    {
      method: "DELETE",
      headers: { Authorization: `Bearer ${secretKey}` },
    },
  );
  return resp.ok || resp.status === 404;
}

async function syncDisplayNameToClerk(
  clerkUserId: string,
  displayName: string,
  secretKey: string,
) {
  const clean = displayName.trim();
  if (!clean) return false;

  // Read current Clerk name first to prevent Clerk <-> Supabase webhook ping-pong loops.
  const currentResp = await fetch(
    `https://api.clerk.com/v1/users/${encodeURIComponent(clerkUserId)}`,
    {
      headers: { Authorization: `Bearer ${secretKey}` },
    },
  );
  if (!currentResp.ok) return false;
  const current = (await currentResp.json()) as {
    first_name?: string | null;
    last_name?: string | null;
  };
  const currentFull = [current.first_name?.trim(), current.last_name?.trim()]
    .filter(Boolean)
    .join(" ")
    .trim();
  if (currentFull === clean) return true;

  const parts = clean.split(/\s+/);
  const first_name = parts[0] ?? clean;
  const last_name = parts.length > 1 ? parts.slice(1).join(" ") : "";

  const patchResp = await fetch(
    `https://api.clerk.com/v1/users/${encodeURIComponent(clerkUserId)}`,
    {
      method: "PATCH",
      headers: {
        Authorization: `Bearer ${secretKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ first_name, last_name }),
    },
  );
  return patchResp.ok;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "METHOD_NOT_ALLOWED" }), {
      status: 405,
      headers: jsonHeaders,
    });
  }

  const webhookSecret = Deno.env.get("SUPABASE_WEBHOOK_SECRET")?.trim() ?? "";
  if (webhookSecret) {
    const provided = req.headers.get("x-webhook-secret")?.trim() ?? "";
    if (provided !== webhookSecret) {
      return new Response(JSON.stringify({ error: "UNAUTHORIZED" }), {
        status: 401,
        headers: jsonHeaders,
      });
    }
  }

  const clerkSecretKey = Deno.env.get("CLERK_SECRET_KEY")?.trim() ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";

  if (!clerkSecretKey || !supabaseUrl || !serviceRoleKey) {
    return new Response(JSON.stringify({ error: "SERVER_MISCONFIGURED" }), {
      status: 500,
      headers: jsonHeaders,
    });
  }

  let payload: DbWebhookPayload;
  try {
    payload = (await req.json()) as DbWebhookPayload;
  } catch {
    return new Response(JSON.stringify({ error: "INVALID_JSON" }), {
      status: 400,
      headers: jsonHeaders,
    });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    // 1. DELETE on `public.profiles` -> delete the user from Clerk.
    if (payload.table === "profiles" && payload.type === "DELETE") {
      const clerkId = String(payload.old_record?.clerk_user_id ?? "").trim();
      if (!clerkId) {
        return new Response(JSON.stringify({ ok: true, skipped: "no_clerk_id" }), {
          status: 200,
          headers: jsonHeaders,
        });
      }
      const deleted = await deleteClerkUser(clerkId, clerkSecretKey);
      return new Response(
        JSON.stringify({ ok: true, action: "clerk_deleted", clerk_user_id: clerkId, deleted }),
        { status: 200, headers: jsonHeaders },
      );
    }

    // 2. DELETE on `public.player_profiles` -> look up parent profile, delete in Clerk & Supabase `profiles`.
    if (payload.table === "player_profiles" && payload.type === "DELETE") {
      const userId = String(payload.old_record?.user_id ?? "").trim();
      if (!userId) {
        return new Response(JSON.stringify({ ok: true, skipped: "no_user_id" }), {
          status: 200,
          headers: jsonHeaders,
        });
      }
      const { data: prof } = await supabase
        .from("profiles")
        .select("id, clerk_user_id")
        .eq("id", userId)
        .maybeSingle();

      const clerkId = String(prof?.clerk_user_id ?? "").trim();
      let deleted = false;
      if (clerkId) {
        deleted = await deleteClerkUser(clerkId, clerkSecretKey);
      }
      await supabase.from("profiles").delete().eq("id", userId);
      return new Response(
        JSON.stringify({
          ok: true,
          action: "profile_and_clerk_deleted",
          user_id: userId,
          clerk_user_id: clerkId || null,
          clerk_deleted: deleted,
        }),
        { status: 200, headers: jsonHeaders },
      );
    }

    // 3. UPDATE on `public.profiles` -> sync deactivation or display_name change to Clerk.
    if (payload.table === "profiles" && payload.type === "UPDATE") {
      const clerkId = String(payload.record?.clerk_user_id ?? "").trim();
      if (!clerkId) {
        return new Response(JSON.stringify({ ok: true, skipped: "no_clerk_id" }), {
          status: 200,
          headers: jsonHeaders,
        });
      }
      if (payload.record?.is_active === false && payload.old_record?.is_active !== false) {
        const deleted = await deleteClerkUser(clerkId, clerkSecretKey);
        return new Response(
          JSON.stringify({ ok: true, action: "clerk_deleted_on_deactivate", deleted }),
          { status: 200, headers: jsonHeaders },
        );
      }
      const nextName = String(payload.record?.display_name ?? "").trim();
      const prevName = String(payload.old_record?.display_name ?? "").trim();
      if (nextName && nextName !== prevName) {
        const synced = await syncDisplayNameToClerk(clerkId, nextName, clerkSecretKey);
        await supabase
          .from("player_profiles")
          .update({ display_name: nextName })
          .eq("user_id", String(payload.record?.id ?? ""));
        return new Response(
          JSON.stringify({ ok: true, action: "name_synced_to_clerk", synced }),
          { status: 200, headers: jsonHeaders },
        );
      }
    }

    // 4. UPDATE on `public.player_profiles` -> sync display_name change to `profiles` and Clerk.
    if (payload.table === "player_profiles" && payload.type === "UPDATE") {
      const userId = String(payload.record?.user_id ?? "").trim();
      const nextName = String(payload.record?.display_name ?? "").trim();
      const prevName = String(payload.old_record?.display_name ?? "").trim();
      if (userId && nextName && nextName !== prevName) {
        const { data: prof } = await supabase
          .from("profiles")
          .select("clerk_user_id")
          .eq("id", userId)
          .maybeSingle();
        await supabase
          .from("profiles")
          .update({ display_name: nextName })
          .eq("id", userId);
        const clerkId = String(prof?.clerk_user_id ?? "").trim();
        const synced = clerkId
          ? await syncDisplayNameToClerk(clerkId, nextName, clerkSecretKey)
          : false;
        return new Response(
          JSON.stringify({ ok: true, action: "player_name_synced_to_clerk", synced }),
          { status: 200, headers: jsonHeaders },
        );
      }
    }

    return new Response(JSON.stringify({ ok: true, ignored: true }), {
      status: 200,
      headers: jsonHeaders,
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : "SYNC_ERROR";
    return new Response(JSON.stringify({ error: msg }), {
      status: 500,
      headers: jsonHeaders,
    });
  }
});
