// Supabase Edge Function: `clerk-sync-profile`
// Called by the Flutter app immediately after Clerk registration, email verification,
// Google OAuth sign-in, or phone OTP verification so the Supabase `public.profiles` row is
// guaranteed to exist without waiting for asynchronous webhook propagation.
//
// SECURITY:
//   * Verifies the caller's Clerk session JWT against Clerk's JWKS RS256 public keys.
//   * Fetches the authoritative Clerk User record from Clerk Backend API (`CLERK_SECRET_KEY`).
//   * NEVER trusts any email/phone verification flag sent in the request body by Flutter!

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
    let requestedLocale: string | null = null;
    try {
      const body = (await req.json()) as { locale?: string };
      if (body?.locale && ["en", "fr", "ar"].includes(body.locale)) {
        requestedLocale = body.locale;
      }
    } catch {
      // Optional JSON body.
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
        p_phone_number: normalized.phoneNumber,
        p_phone_verified_at: normalized.phoneVerifiedAt,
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
    const phoneVerified = Boolean(normalized.phoneVerifiedAt);
    const accessAllowed = Boolean(profile?.is_active) &&
      (emailVerified || phoneVerified);

    return new Response(
      JSON.stringify({
        ok: true,
        profile,
        email_verified: emailVerified,
        phone_verified: phoneVerified,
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
