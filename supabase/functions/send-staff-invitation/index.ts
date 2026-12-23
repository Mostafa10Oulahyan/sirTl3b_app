// Supabase Edge Function: `send-staff-invitation`
// Sends a branded universal staff invitation email via Resend (or returns the
// universal invite link when `RESEND_API_KEY` is not configured in local dev).
//
// SECURITY:
//   * Verifies caller's Clerk session JWT (`verifyClerkSessionJwt`).
//   * Verifies caller is an active Owner of `tenant_id` in PostgreSQL.
//   * Never creates or transmits a password for the invited staff member.
//   * Invitation token is single-use, expiring, revocable, and hashed in PostgreSQL.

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

function roleLabel(role: string): string {
  switch (role) {
    case "manager":
      return "Manager";
    case "receptionist":
      return "Receptionist";
    case "staff":
      return "Groundskeeper";
    default:
      return "Staff";
  }
}

function resolveOrigin(requestedBaseUrl: string | undefined, configuredUrl: string): string {
  const fallback = configuredUrl.replace(/\/+$/, "") || "https://sirt3lb.app";
  const raw = (requestedBaseUrl ?? "").trim();
  if (!raw) return fallback;
  try {
    const parsed = new URL(raw);
    const isLocalhost =
      (parsed.protocol === "http:" || parsed.protocol === "https:") &&
      (parsed.hostname === "localhost" || parsed.hostname === "127.0.0.1");
    const matchesProd =
      parsed.hostname === "sirt3lb.app" || parsed.hostname === "app.sirt3lb.app";
    if (isLocalhost) {
      return `${parsed.protocol}//${parsed.host}`;
    }
    if (matchesProd) {
      return fallback;
    }
  } catch {
    // ignore malformed origin
  }
  return fallback;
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
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
  const publicSiteUrl = Deno.env.get("PUBLIC_SITE_URL")?.trim() || "https://sirt3lb.app";
  const appPublicUrl = Deno.env.get("APP_PUBLIC_URL")?.trim() || "https://app.sirt3lb.app";
  const downloadPageUrl = Deno.env.get("DOWNLOAD_PAGE_URL")?.trim() || "https://sirt3lb.app/download";
  const resendApiKey = Deno.env.get("RESEND_API_KEY")?.trim() ?? "";
  const fromEmail =
    Deno.env.get("INVITE_FROM_EMAIL")?.trim() || "SIR TL3B <invites@sirt3lb.app>";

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

  let body: {
    tenant_id?: string;
    email?: string;
    role?: string;
    invitation_token?: string;
    invitation_expires_at?: string;
    base_url?: string;
  };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "INVALID_JSON" }, 400);
  }

  const tenantId = (body.tenant_id ?? "").trim();
  const invitedEmail = (body.email ?? "").trim().toLowerCase();
  const role = (body.role ?? "staff").trim().toLowerCase();
  const rawToken = (body.invitation_token ?? "").trim();

  if (!tenantId || !invitedEmail || !rawToken || role === "owner") {
    return jsonResponse({ error: "INVALID_ARGUMENT" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // Verify caller is an active Owner of this tenant
  const { data: profile } = await admin
    .from("profiles")
    .select("id, display_name")
    .eq("clerk_user_id", clerkUserId)
    .maybeSingle();

  if (!profile) {
    return jsonResponse({ error: "PROFILE_NOT_FOUND" }, 404);
  }

  const { data: membership } = await admin
    .from("tenant_members")
    .select("role, status")
    .eq("tenant_id", tenantId)
    .eq("user_id", profile.id)
    .eq("status", "active")
    .maybeSingle();

  if (!membership || membership.role !== "owner") {
    return jsonResponse({ error: "FORBIDDEN" }, 403);
  }

  const { data: tenant } = await admin
    .from("tenants")
    .select("name")
    .eq("id", tenantId)
    .maybeSingle();

  const tenantName = tenant?.name ?? "SIR TL3B Venue";
  const inviterName = profile.display_name ?? "Venue Owner";
  const origin = resolveOrigin(body.base_url, publicSiteUrl);
  const encodedToken = encodeURIComponent(rawToken);
  const inviteUrl = `${origin}/invite/${encodedToken}`;
  const webAppUrl = `${appPublicUrl.replace(/\/+$/, "")}/?invite=${encodedToken}`;
  const downloadUrl = `${downloadPageUrl.replace(/\/+$/, "")}?invite=${encodedToken}`;
  const roleName = roleLabel(role);

  if (!resendApiKey) {
    return jsonResponse({
      email_sent: false,
      reason: "RESEND_API_KEY_NOT_CONFIGURED",
      invite_url: inviteUrl,
      web_app_url: webAppUrl,
      download_url: downloadUrl,
      role: roleName,
      tenant_name: tenantName,
    });
  }

  const html = `
    <div style="font-family:Inter,Arial,sans-serif;background:#0A0E0B;color:#F5F7F3;padding:32px;border-radius:16px;max-width:560px;margin:0 auto;">
      <p style="color:#B8F36B;font-weight:700;letter-spacing:1.4px;font-size:12px;margin:0 0 8px;">SIR TL3B · STAFF INVITATION</p>
      <h1 style="font-size:22px;margin:0 0 12px;color:#F5F7F3;">You're invited to join ${tenantName}</h1>
      <p style="color:#8C9A8E;font-size:14px;line-height:1.5;margin:0 0 20px;">
        <strong style="color:#F5F7F3;">${inviterName}</strong> invited you to join
        <strong style="color:#F5F7F3;">${tenantName}</strong> on SIR TL3B as a
        <strong style="color:#B8F36B;">${roleName}</strong>.
      </p>
      <a href="${inviteUrl}" style="display:inline-block;background:#B8F36B;color:#101510;font-weight:700;text-decoration:none;padding:13px 22px;border-radius:10px;font-size:14px;">
        Review &amp; Accept Invitation
      </a>
      <p style="color:#8C9A8E;font-size:13px;margin:16px 0 0;">
        Or <a href="${webAppUrl}" style="color:#B8F36B;text-decoration:underline;">open in Web App</a> ·
        <a href="${downloadUrl}" style="color:#B8F36B;text-decoration:underline;">Download Android / iOS</a>
      </p>
      <p style="color:#8C9A8E;font-size:12px;line-height:1.5;margin:24px 0 8px;">
        Sign in or create your own SIR TL3B account using <strong style="color:#F5F7F3;">${invitedEmail}</strong> and verify your email to accept.
        This invitation is single-use and expires in 7 days.
      </p>
      <p style="color:#8C9A8E;font-size:12px;margin:12px 0 0;">
        Installing the mobile app? Open <strong>Profile → Tenant &amp; Staff Spaces → Join Staff Space</strong> and paste this code:<br/>
        <code style="display:inline-block;margin-top:6px;padding:6px 10px;background:#1A211B;border-radius:6px;color:#B8F36B;word-break:break-all;">${rawToken}</code>
      </p>
    </div>
  `;

  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${resendApiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: fromEmail,
      to: [invitedEmail],
      subject: `You're invited to join ${tenantName} as ${roleName} · SIR TL3B`,
      html,
    }),
  });

  if (!res.ok) {
    const errText = await res.text();
    return jsonResponse(
      {
        email_sent: false,
        reason: "EMAIL_PROVIDER_ERROR",
        detail: errText,
        invite_url: inviteUrl,
      },
      502,
    );
  }

  return jsonResponse({
    email_sent: true,
    invite_url: inviteUrl,
    role: roleName,
    tenant_name: tenantName,
  });
});
