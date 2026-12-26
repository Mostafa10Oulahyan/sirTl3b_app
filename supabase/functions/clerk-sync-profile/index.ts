// Supabase Edge Function: `clerk-sync-profile`
// Called by the Flutter app immediately after Clerk registration, email verification,
// or Google OAuth sign-in so the Supabase `public.profiles` row is guaranteed to exist
// without waiting for asynchronous webhook propagation.
//
// SECURITY:
//   * Verifies the caller's Clerk session JWT against Clerk's JWKS RS256 public keys.
//   * Fetches the authoritative Clerk User record from Clerk Backend API (`CLERK_SECRET_KEY`).
//   * NEVER trusts any email verification flag sent in the request body by Flutter!

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import {
  extractClerkProfile,
  fetchClerkUser,
  verifyClerkSessionJwt,
} from "../_shared/clerk.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "METHOD_NOT_ALLOWED" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    return new Response(JSON.stringify({ error: "NOT_AUTHENTICATED" }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
  const sessionToken = authHeader.slice("Bearer ".length).trim();

  const clerkDomain = Deno.env.get("CLERK_FRONTEND_API_DOMAIN")?.trim() ?? "";
  const clerkSecretKey = Deno.env.get("CLERK_SECRET_KEY")?.trim() ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";

  if (!clerkDomain || !clerkSecretKey || !supabaseUrl || !serviceRoleKey) {
    return new Response(JSON.stringify({ error: "SERVER_MISCONFIGURED" }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  let verifiedJwt;
  try {
    verifiedJwt = await verifyClerkSessionJwt(sessionToken, clerkDomain);
  } catch (err) {
    const code = err instanceof Error ? err.message : "INVALID_CLERK_TOKEN";
    return new Response(JSON.stringify({ error: code }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    let action: string | null = null;
    let requestedLocale: string | null = null;
    let requestedDisplayName: string | null = null;
    let requestedUsername: string | null = null;
    let avatarBase64: string | null = null;
    let avatarMimeType = "image/jpeg";
    try {
      const body = (await req.json()) as {
        action?: string;
        locale?: string;
        display_name?: string;
        username?: string;
        avatar_base64?: string;
        avatar_mime_type?: string;
      };
      if (typeof body?.action === "string" && body.action.trim()) {
        action = body.action.trim().toLowerCase();
      }
      if (body?.locale && ["en", "fr", "ar"].includes(body.locale)) {
        requestedLocale = body.locale;
      }
      if (typeof body?.display_name === "string" && body.display_name.trim()) {
        requestedDisplayName = body.display_name.trim();
      }
      if (typeof body?.username === "string" && body.username.trim()) {
        requestedUsername = body.username.trim();
      }
      if (typeof body?.avatar_base64 === "string" && body.avatar_base64.trim()) {
        avatarBase64 = body.avatar_base64.trim();
      }
      if (typeof body?.avatar_mime_type === "string" && body.avatar_mime_type.trim()) {
        avatarMimeType = body.avatar_mime_type.trim();
      }
    } catch {
      // Optional JSON body.
    }

    // Atomic full-account deletion: removes BOTH Supabase profile and Clerk user.
    if (action === "delete_account") {
      const supabase = createClient(supabaseUrl, serviceRoleKey, {
        auth: { persistSession: false, autoRefreshToken: false },
      });
      const { data: dbResult, error: dbErr } = await supabase.rpc(
        "delete_clerk_user",
        {
          p_clerk_user_id: verifiedJwt.sub,
          p_reason: "user_deleted_in_app",
        },
      );
      const clerkResp = await fetch(
        `https://api.clerk.com/v1/users/${encodeURIComponent(verifiedJwt.sub)}`,
        {
          method: "DELETE",
          headers: { Authorization: `Bearer ${clerkSecretKey}` },
        },
      ).catch(() => null);

      return new Response(
        JSON.stringify({
          ok: !dbErr,
          supabase: dbResult ?? null,
          supabase_error: dbErr?.message ?? null,
          clerk_deleted: Boolean(clerkResp && (clerkResp.ok || clerkResp.status === 404)),
        }),
        {
          status: dbErr ? 500 : 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    // Optional profile write-back to Clerk Backend API (used by native iOS/Android).
    if (requestedDisplayName || requestedUsername) {
      const patch: Record<string, string> = {};
      if (requestedDisplayName) {
        const parts = requestedDisplayName.split(/\s+/);
        patch.first_name = parts[0] ?? requestedDisplayName;
        patch.last_name = parts.length > 1 ? parts.slice(1).join(" ") : "";
      }
      if (requestedUsername) {
        patch.username = requestedUsername;
      }
      await fetch(`https://api.clerk.com/v1/users/${encodeURIComponent(verifiedJwt.sub)}`, {
        method: "PATCH",
        headers: {
          Authorization: `Bearer ${clerkSecretKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(patch),
      }).catch(() => null);
    }

    if (avatarBase64) {
      try {
        const raw = atob(avatarBase64);
        const bytes = new Uint8Array(raw.length);
        for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
        const ext = avatarMimeType.includes("png")
          ? "png"
          : avatarMimeType.includes("webp")
          ? "webp"
          : "jpg";
        const form = new FormData();
        form.append("file", new Blob([bytes], { type: avatarMimeType }), `avatar.${ext}`);
        await fetch(
          `https://api.clerk.com/v1/users/${encodeURIComponent(verifiedJwt.sub)}/profile_image`,
          {
            method: "POST",
            headers: { Authorization: `Bearer ${clerkSecretKey}` },
            body: form,
          },
        );
      } catch {
        // Non-fatal: continue syncing Supabase profile.
      }
    }

    const clerkUser = await fetchClerkUser(verifiedJwt.sub, clerkSecretKey);
    const normalized = extractClerkProfile(clerkUser);

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: profile, error: syncError } = await supabase.rpc(
      "sync_clerk_user",
      {
        p_clerk_user_id: normalized.clerkUserId,
        p_email: normalized.email,
        p_email_verified_at: normalized.emailVerifiedAt,
        p_display_name: normalized.displayName,
        p_username: normalized.username,
        p_avatar_url: normalized.avatarUrl,
        p_locale: requestedLocale ?? normalized.locale,
      },
    );

    if (syncError) {
      const status = syncError.code === "23505" ? 409 : 400;
      return new Response(
        JSON.stringify({ error: syncError.message, code: syncError.code }),
        {
          status,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const emailVerified = Boolean(normalized.emailVerifiedAt);
    const accessAllowed = Boolean(profile?.is_active) && emailVerified;

    return new Response(
      JSON.stringify({
        ok: true,
        profile,
        email_verified: emailVerified,
        access_allowed: accessAllowed,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch (err) {
    const message = err instanceof Error ? err.message : "PROFILE_SYNC_FAILED";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
