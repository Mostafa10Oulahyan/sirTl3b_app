// Shared Svix HMAC-SHA256 webhook signature verifier (WebCrypto, zero external runtime dependencies).
// Clerk signs all webhook requests (including `sms.created`, `user.created`, `user.updated`, `user.deleted`)
// using Svix headers: `svix-id`, `svix-timestamp`, and `svix-signature`.

const TOLERANCE_SECONDS = 300; // 5 minutes replay window

function base64ToBytes(b64: string): Uint8Array {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) {
    out[i] = bin.charCodeAt(i);
  }
  return out;
}

function bytesToBase64(bytes: Uint8Array): string {
  let bin = "";
  for (let i = 0; i < bytes.length; i++) {
    bin += String.fromCharCode(bytes[i]);
  }
  return btoa(bin);
}

function timingSafeEqual(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff === 0;
}

export interface VerifiedSvixEvent<T = Record<string, unknown>> {
  svixId: string;
  timestamp: number;
  payload: T;
}

export async function verifySvixWebhook<T = Record<string, unknown>>(
  rawBody: string,
  headers: Headers,
  signingSecret: string,
): Promise<VerifiedSvixEvent<T>> {
  const svixId = headers.get("svix-id")?.trim() ?? "";
  const svixTimestamp = headers.get("svix-timestamp")?.trim() ?? "";
  const svixSignature = headers.get("svix-signature")?.trim() ?? "";

  if (!svixId || !svixTimestamp || !svixSignature) {
    throw new Error("SVIX_MISSING_HEADERS");
  }

  const tsSeconds = Number(svixTimestamp);
  if (!Number.isFinite(tsSeconds)) {
    throw new Error("SVIX_INVALID_TIMESTAMP");
  }

  const nowSeconds = Math.floor(Date.now() / 1000);
  if (Math.abs(nowSeconds - tsSeconds) > TOLERANCE_SECONDS) {
    throw new Error("SVIX_TIMESTAMP_EXPIRED");
  }

  const secretRaw = signingSecret.startsWith("whsec_")
    ? signingSecret.slice("whsec_".length)
    : signingSecret;
  const secretBytes = base64ToBytes(secretRaw);

  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    secretBytes,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const signedContent = new TextEncoder().encode(
    `${svixId}.${svixTimestamp}.${rawBody}`,
  );
  const expectedMac = new Uint8Array(
    await crypto.subtle.sign("HMAC", cryptoKey, signedContent),
  );
  const expectedB64 = bytesToBase64(expectedMac);
  const expectedBytes = new TextEncoder().encode(expectedB64);

  const candidates = svixSignature
    .split(" ")
    .map((part) => part.trim())
    .filter((part) => part.startsWith("v1,"))
    .map((part) => part.slice(3));

  let matched = false;
  for (const candidate of candidates) {
    const candidateBytes = new TextEncoder().encode(candidate);
    if (timingSafeEqual(expectedBytes, candidateBytes)) {
      matched = true;
      break;
    }
  }

  if (!matched) {
    throw new Error("SVIX_INVALID_SIGNATURE");
  }

  return {
    svixId,
    timestamp: tsSeconds,
    payload: JSON.parse(rawBody) as T,
  };
}
