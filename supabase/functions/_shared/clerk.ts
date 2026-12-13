// Shared Clerk JWT (JWKS RS256) verifier and Clerk Backend API user extractor.
// Never trusts client-submitted verification flags: always verifies the Clerk JWT signature
// and reads verification state directly from Clerk's authoritative User object.

export interface ClerkEmailAddress {
  id: string;
  email_address: string;
  verification?: {
    status?: string;
  } | null;
}

export interface ClerkPhoneNumber {
  id: string;
  phone_number: string;
  verification?: {
    status?: string;
  } | null;
}

export interface ClerkUserPayload {
  id: string;
  username?: string | null;
  first_name?: string | null;
  last_name?: string | null;
  image_url?: string | null;
  profile_image_url?: string | null;
  primary_email_address_id?: string | null;
  primary_phone_number_id?: string | null;
  email_addresses?: ClerkEmailAddress[];
  phone_numbers?: ClerkPhoneNumber[];
  public_metadata?: Record<string, unknown> | null;
  unsafe_metadata?: Record<string, unknown> | null;
  updated_at?: number | null;
  created_at?: number | null;
}

export interface NormalizedClerkProfile {
  clerkUserId: string;
  email: string | null;
  emailVerifiedAt: string | null;
  phoneNumber: string | null;
  phoneVerifiedAt: string | null;
  displayName: string | null;
  username: string | null;
  avatarUrl: string | null;
  locale: string | null;
}

function base64UrlToBytes(input: string): Uint8Array {
  const padded = input.replace(/-/g, "+").replace(/_/g, "/") +
    "===".slice((input.length + 3) % 4);
  const bin = atob(padded);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) {
    bytes[i] = bin.charCodeAt(i);
  }
  return bytes;
}

function decodeJsonPart<T>(b64url: string): T {
  const text = new TextDecoder().decode(base64UrlToBytes(b64url));
  return JSON.parse(text) as T;
}

export async function verifyClerkSessionJwt(
  token: string,
  clerkFrontendDomain: string,
): Promise<{ sub: string; sid?: string; iss: string }> {
  const parts = token.split(".");
  if (parts.length !== 3) {
    throw new Error("INVALID_JWT_FORMAT");
  }

  const header = decodeJsonPart<{ alg?: string; kid?: string }>(parts[0]);
  const claims = decodeJsonPart<{
    sub?: string;
    sid?: string;
    iss?: string;
    exp?: number;
    nbf?: number;
  }>(parts[1]);

  if (header.alg !== "RS256" || !header.kid) {
    throw new Error("UNSUPPORTED_JWT_ALG");
  }

  const cleanDomain = clerkFrontendDomain
    .replace(/^https?:\/\//, "")
    .replace(/\/+$/, "");
  const expectedIssuer = `https://${cleanDomain}`;
  if (!claims.sub || claims.iss !== expectedIssuer) {
    throw new Error("INVALID_JWT_ISSUER_OR_SUB");
  }

  const now = Math.floor(Date.now() / 1000);
  if (typeof claims.exp === "number" && claims.exp < now - 15) {
    throw new Error("JWT_EXPIRED");
  }
  if (typeof claims.nbf === "number" && claims.nbf > now + 15) {
    throw new Error("JWT_NOT_ACTIVE_YET");
  }

  const jwksResp = await fetch(`${expectedIssuer}/.well-known/jwks.json`);
  if (!jwksResp.ok) {
    throw new Error(`JWKS_FETCH_FAILED_${jwksResp.status}`);
  }
  const jwks = (await jwksResp.json()) as {
    keys?: Array<JsonWebKey & { kid?: string }>;
  };
  const jwk = jwks.keys?.find((k) => k.kid === header.kid);
  if (!jwk) {
    throw new Error("JWKS_KID_NOT_FOUND");
  }

  const publicKey = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"],
  );

  const signedBytes = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  const sigBytes = base64UrlToBytes(parts[2]);
  const valid = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    publicKey,
    sigBytes,
    signedBytes,
  );
  if (!valid) {
    throw new Error("JWT_SIGNATURE_INVALID");
  }

  return { sub: claims.sub, sid: claims.sid, iss: claims.iss };
}

export async function fetchClerkUser(
  clerkUserId: string,
  clerkSecretKey: string,
): Promise<ClerkUserPayload> {
  const resp = await fetch(
    `https://api.clerk.com/v1/users/${encodeURIComponent(clerkUserId)}`,
    {
      headers: {
        Authorization: `Bearer ${clerkSecretKey}`,
        "Content-Type": "application/json",
      },
    },
  );
  if (!resp.ok) {
    throw new Error(`CLERK_API_ERROR_${resp.status}`);
  }
  return (await resp.json()) as ClerkUserPayload;
}

export function extractClerkProfile(
  user: ClerkUserPayload,
): NormalizedClerkProfile {
  const emails = user.email_addresses ?? [];
  const primaryEmail =
    emails.find((e) => e.id === user.primary_email_address_id) ??
    emails.find((e) => e.verification?.status === "verified") ??
    emails[0] ??
    null;

  const phones = user.phone_numbers ?? [];
  const primaryPhone =
    phones.find((p) => p.id === user.primary_phone_number_id) ??
    phones.find((p) => p.verification?.status === "verified") ??
    phones[0] ??
    null;

  const refIso = user.updated_at
    ? new Date(user.updated_at).toISOString()
    : new Date().toISOString();

  const emailVerified = primaryEmail?.verification?.status === "verified";
  const phoneVerified = primaryPhone?.verification?.status === "verified";

  const fullName = [user.first_name?.trim(), user.last_name?.trim()]
    .filter((s): s is string => Boolean(s && s.length > 0))
    .join(" ")
    .trim();

  const rawLocale = (user.public_metadata?.locale ??
    user.unsafe_metadata?.locale) as string | undefined;
  const locale = rawLocale && ["en", "fr", "ar"].includes(rawLocale)
    ? rawLocale
    : null;

  return {
    clerkUserId: user.id,
    email: primaryEmail?.email_address?.trim().toLowerCase() ?? null,
    emailVerifiedAt: emailVerified ? refIso : null,
    phoneNumber: primaryPhone?.phone_number?.trim() ?? null,
    phoneVerifiedAt: phoneVerified ? refIso : null,
    displayName: fullName.length >= 2 ? fullName : null,
    username: user.username?.trim() ?? null,
    avatarUrl: user.image_url ?? user.profile_image_url ?? null,
    locale,
  };
}
