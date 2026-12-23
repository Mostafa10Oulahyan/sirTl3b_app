// Supabase Edge Function: `stripe-checkout`
// Creates a Stripe Checkout Session for an existing SIR TL3B booking.
//
// SECURITY:
//   * Verifies the caller's Clerk session JWT via Clerk JWKS (`verifyClerkSessionJwt`).
//   * Reads the authoritative booking price & currency (`MAD`) from PostgreSQL
//     `public.bookings` — NEVER trusts any client-submitted price or amount!
//   * Uses `STRIPE_SECRET_KEY` (sk_test_ / rk_test_ / sk_live_) strictly server-side.
//   * Verifies the authenticated caller owns the booking before creating the session.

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
  const sessionToken = authHeader.slice("Bearer ".length).trim();

  const clerkDomain = Deno.env.get("CLERK_FRONTEND_API_DOMAIN")?.trim() ?? "";
  const stripeKey = Deno.env.get("STRIPE_SECRET_KEY")?.trim() ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";

  if (!stripeKey) {
    return jsonResponse({ error: "STRIPE_NOT_CONFIGURED" }, 500);
  }
  if (!clerkDomain || !supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ error: "SERVER_MISCONFIGURED" }, 500);
  }

  let clerkUserId: string;
  try {
    const verified = await verifyClerkSessionJwt(sessionToken, clerkDomain);
    clerkUserId = verified.sub;
  } catch (err) {
    return jsonResponse(
      { error: "INVALID_CLERK_TOKEN", detail: String(err) },
      401,
    );
  }

  let payload: {
    booking_id?: string;
    success_url?: string;
    cancel_url?: string;
  };
  try {
    payload = await req.json();
  } catch {
    return jsonResponse({ error: "INVALID_JSON" }, 400);
  }

  const bookingId = (payload.booking_id ?? "").trim();
  if (!bookingId) {
    return jsonResponse({ error: "BOOKING_ID_REQUIRED" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // 1. Resolve caller's profile_id from verified Clerk sub.
  const { data: profile, error: profErr } = await admin
    .from("profiles")
    .select("id, email, display_name")
    .eq("clerk_user_id", clerkUserId)
    .maybeSingle();

  if (profErr || !profile) {
    return jsonResponse({ error: "PROFILE_NOT_FOUND" }, 404);
  }

  // 2. Load authoritative booking price from PostgreSQL and enforce ownership.
  const { data: booking, error: bookErr } = await admin
    .from("bookings")
    .select(
      "id, player_id, tenant_id, pitch_id, total_price, currency_code, status, booking_date, start_time, end_time, pitches(name)",
    )
    .eq("id", bookingId)
    .maybeSingle();

  if (bookErr || !booking) {
    return jsonResponse({ error: "BOOKING_NOT_FOUND" }, 404);
  }
  if (booking.player_id !== profile.id) {
    return jsonResponse({ error: "FORBIDDEN" }, 403);
  }

  const totalAmount = Number(booking.total_price ?? 0);
  if (!Number.isFinite(totalAmount) || totalAmount <= 0) {
    return jsonResponse({ error: "INVALID_BOOKING_AMOUNT" }, 400);
  }

  // Stripe expects amounts in minor units (centimes for MAD: 1 MAD = 100 centimes).
  const unitAmount = Math.round(totalAmount * 100);
  const currency = String(booking.currency_code ?? "MAD").toLowerCase();
  const pitchName =
    (booking.pitches as { name?: string } | null)?.name ?? "Football Pitch";

  const successUrl =
    payload.success_url?.trim() ||
    "http://localhost:55721/payment-return?status=success&booking_id=" +
      encodeURIComponent(bookingId);
  const cancelUrl =
    payload.cancel_url?.trim() ||
    "http://localhost:55721/payment-return?status=cancelled&booking_id=" +
      encodeURIComponent(bookingId);

  // 3. Create Stripe Checkout Session via official REST API.
  const form = new URLSearchParams({
    mode: "payment",
    success_url: successUrl,
    cancel_url: cancelUrl,
    "line_items[0][quantity]": "1",
    "line_items[0][price_data][currency]": currency,
    "line_items[0][price_data][unit_amount]": String(unitAmount),
    "line_items[0][price_data][product_data][name]": `SIR TL3B · ${pitchName}`,
    "line_items[0][price_data][product_data][description]":
      `Booking ${booking.booking_date} (${booking.start_time} - ${booking.end_time})`,
    "metadata[booking_id]": bookingId,
    "metadata[tenant_id]": String(booking.tenant_id ?? ""),
    "metadata[profile_id]": String(profile.id),
    "metadata[clerk_user_id]": clerkUserId,
  });
  if (profile.email) {
    form.set("customer_email", String(profile.email));
  }

  const stripeRes = await fetch(
    "https://api.stripe.com/v1/checkout/sessions",
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${stripeKey}`,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: form.toString(),
    },
  );

  const stripeData = await stripeRes.json();
  if (!stripeRes.ok) {
    return jsonResponse(
      {
        error: "STRIPE_API_ERROR",
        detail: stripeData?.error?.message ?? "Stripe request failed",
      },
      stripeRes.status,
    );
  }

  return jsonResponse({
    session_id: stripeData.id,
    checkout_url: stripeData.url,
    amount_minor: unitAmount,
    currency,
  });
});
