// ============================================================================
// Supabase Edge Function: send-chat-push
// Triggered by Supabase Database Webhook on INSERT into public.transfer_chats.
// Delivers background & terminated OS push notifications via FCM HTTP v1 API.
// Zero third-party imports — uses native Deno fetch + Web Crypto RSASSA-PKCS1-v1_5.
// ============================================================================

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const GOOGLE_TOKEN_URL = "https://oauth2.googleapis.com/token";
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

interface FirebaseCredentials {
  projectId: string;
  clientEmail: string;
  privateKey: string;
}

interface TransferChatRecord {
  id?: string;
  ad_id?: string | null;
  listing_id?: string | null;
  thread_id?: string | null;
  buyer_id?: string | null;
  sender_id?: string | null;
  sender_name?: string | null;
  message?: string | null;
}

// Warm in-memory cache for Google OAuth2 access token across invocations
let cachedAccessToken: { token: string; expiresAtMs: number } | null = null;

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function base64UrlEncodeBytes(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.byteLength; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function base64UrlEncodeJson(obj: unknown): string {
  return base64UrlEncodeBytes(new TextEncoder().encode(JSON.stringify(obj)));
}

function pemToPkcs8Der(pem: string): ArrayBuffer {
  const normalized = pem
    .trim()
    .replace(/^["']|["']$/g, "")
    .replace(/\\n/g, "\n")
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const binary = atob(normalized);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

/**
 * Supports EITHER:
 *  - FIREBASE_SERVICE_ACCOUNT_JSON (paste entire downloaded Firebase service-account .json)
 *  - OR FIREBASE_PROJECT_ID + FIREBASE_CLIENT_EMAIL + FIREBASE_PRIVATE_KEY
 */
function loadFirebaseCredentials(): FirebaseCredentials {
  const rawJson = (Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") ?? "").trim();
  if (rawJson.length > 0) {
    const parsed = JSON.parse(rawJson);
    if (!parsed.project_id || !parsed.client_email || !parsed.private_key) {
      throw new Error(
        "FIREBASE_SERVICE_ACCOUNT_JSON is missing project_id, client_email, or private_key.",
      );
    }
    return {
      projectId: String(parsed.project_id).trim(),
      clientEmail: String(parsed.client_email).trim(),
      privateKey: String(parsed.private_key),
    };
  }

  const projectId = (Deno.env.get("FIREBASE_PROJECT_ID") ?? "").trim();
  const clientEmail = (Deno.env.get("FIREBASE_CLIENT_EMAIL") ?? "").trim();
  const privateKey = Deno.env.get("FIREBASE_PRIVATE_KEY") ?? "";

  if (!projectId || !clientEmail || !privateKey.trim()) {
    throw new Error(
      "Missing Firebase secrets. Set FIREBASE_SERVICE_ACCOUNT_JSON or FIREBASE_PROJECT_ID / FIREBASE_CLIENT_EMAIL / FIREBASE_PRIVATE_KEY.",
    );
  }

  return { projectId, clientEmail, privateKey };
}

async function getGoogleAccessToken(creds: FirebaseCredentials): Promise<string> {
  const nowMs = Date.now();
  if (cachedAccessToken && nowMs < cachedAccessToken.expiresAtMs - 60_000) {
    return cachedAccessToken.token;
  }

  const nowSec = Math.floor(nowMs / 1000);
  const header = base64UrlEncodeJson({ alg: "RS256", typ: "JWT" });
  const claimSet = base64UrlEncodeJson({
    iss: creds.clientEmail,
    scope: FCM_SCOPE,
    aud: GOOGLE_TOKEN_URL,
    iat: nowSec,
    exp: nowSec + 3600,
  });

  const unsignedJwt = `${header}.${claimSet}`;
  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToPkcs8Der(creds.privateKey),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const signatureBuffer = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(unsignedJwt),
  );
  const assertion = `${unsignedJwt}.${base64UrlEncodeBytes(new Uint8Array(signatureBuffer))}`;

  const res = await fetch(GOOGLE_TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });

  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Google OAuth2 token exchange failed (${res.status}): ${errText}`);
  }

  const tokenData = await res.json();
  const accessToken = String(tokenData.access_token ?? "");
  const expiresInSec = Number(tokenData.expires_in ?? 3600);
  cachedAccessToken = {
    token: accessToken,
    expiresAtMs: nowMs + expiresInSec * 1000,
  };
  return accessToken;
}

function resolveBuyerId(record: TransferChatRecord): string {
  const direct = (record.buyer_id ?? "").trim();
  if (UUID_RE.test(direct)) return direct;

  const threadId = (record.thread_id ?? "").trim();
  if (threadId.includes("_")) {
    const candidate = threadId.split("_").slice(1).join("_").trim();
    if (UUID_RE.test(candidate)) return candidate;
  }
  return "";
}

function truncatePreview(text: string, maxChars = 115): string {
  const collapsed = text.replace(/\s+/g, " ").trim();
  if (collapsed.length <= maxChars) return collapsed;
  return `${collapsed.slice(0, maxChars - 1)}…`;
}

/**
 * Produces a deterministic <= 48-byte ASCII hex collapse key from any
 * threadId / listingId so Apple's 64-byte `apns-collapse-id` limit and
 * Android notification tags are never exceeded (raw "{uuid}_{uuid}" is 73 bytes).
 */
async function buildSafeCollapseId(rawKey: string): Promise<string> {
  const trimmed = rawKey.trim();
  if (!trimmed) return "";
  if (trimmed.length <= 48 && /^[\x20-\x7E]+$/.test(trimmed)) {
    return trimmed;
  }
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(trimmed),
  );
  const hex = Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
  return `rh_${hex.slice(0, 40)}`; // 43 ASCII bytes (strictly <= 64 bytes)
}

async function sbRestGet(
  supabaseUrl: string,
  serviceRoleKey: string,
  pathWithQuery: string,
): Promise<unknown[]> {
  const res = await fetch(`${supabaseUrl}/rest/v1/${pathWithQuery}`, {
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
      Accept: "application/json",
    },
  });
  if (!res.ok) {
    throw new Error(`PostgREST GET failed (${res.status}): ${await res.text()}`);
  }
  const data = await res.json();
  return Array.isArray(data) ? data : [];
}

async function deleteStaleToken(
  supabaseUrl: string,
  serviceRoleKey: string,
  fcmToken: string,
): Promise<void> {
  try {
    const qs = new URLSearchParams({ fcm_token: `eq.${fcmToken}` }).toString();
    await fetch(`${supabaseUrl}/rest/v1/user_device_tokens?${qs}`, {
      method: "DELETE",
      headers: {
        apikey: serviceRoleKey,
        Authorization: `Bearer ${serviceRoleKey}`,
      },
    });
  } catch (e) {
    console.warn("[send-chat-push] Failed deleting stale token:", e);
  }
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return jsonResponse({ ok: true, skipped: "method_not_post" }, 200);
  }

  // 1. Webhook secret verification
  const expectedSecret = (Deno.env.get("PUSH_WEBHOOK_SECRET") ?? "").trim();
  const receivedSecret = (req.headers.get("x-webhook-secret") ?? "").trim();
  if (!expectedSecret || receivedSecret !== expectedSecret) {
    return jsonResponse({ error: "Unauthorized webhook request" }, 401);
  }

  let payload: { type?: string; table?: string; record?: TransferChatRecord };
  try {
    payload = await req.json();
  } catch {
    return jsonResponse({ error: "Invalid JSON payload" }, 400);
  }

  if (payload.type !== "INSERT" || !payload.record) {
    return jsonResponse({ ok: true, skipped: "not_insert" }, 200);
  }

  const record = payload.record;
  const listingId = String(record.ad_id ?? record.listing_id ?? "").trim();
  const senderId = String(record.sender_id ?? "").trim();
  const buyerId = resolveBuyerId(record);
  const threadId =
    String(record.thread_id ?? "").trim() ||
    (listingId && buyerId ? `${listingId}_${buyerId}` : "");
  const messageText = String(record.message ?? "").trim();

  if (!UUID_RE.test(listingId) || !UUID_RE.test(senderId)) {
    return jsonResponse({ ok: true, skipped: "missing_listing_or_sender" }, 200);
  }

  const supabaseUrl = (Deno.env.get("SUPABASE_URL") ?? "").replace(/\/+$/, "");
  const serviceRoleKey = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ error: "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY" }, 500);
  }

  try {
    // 2. Fetch listing (seller_id, title) & sender profile (full_name) in parallel
    const listingQs = new URLSearchParams({
      select: "id,title,seller_id",
      id: `eq.${listingId}`,
      limit: "1",
    }).toString();
    const senderQs = new URLSearchParams({
      select: "full_name",
      id: `eq.${senderId}`,
      limit: "1",
    }).toString();

    const [listingRows, senderRows] = await Promise.all([
      sbRestGet(supabaseUrl, serviceRoleKey, `resale_listings?${listingQs}`),
      sbRestGet(supabaseUrl, serviceRoleKey, `profiles?${senderQs}`),
    ]);

    const listing = (listingRows[0] ?? null) as
      | { id?: string; title?: string; seller_id?: string }
      | null;
    if (!listing || !listing.seller_id) {
      return jsonResponse({ ok: true, skipped: "listing_not_found" }, 200);
    }

    const sellerId = String(listing.seller_id).trim();
    const recipientId = senderId === sellerId ? buyerId : sellerId;
    if (!UUID_RE.test(recipientId) || recipientId === senderId) {
      return jsonResponse({ ok: true, skipped: "no_distinct_recipient" }, 200);
    }

    // 3. Respect mutual user_blocks (neither direction sends a push)
    const blockQs = new URLSearchParams({
      select: "id",
      or: `(and(blocker_id.eq.${senderId},blocked_id.eq.${recipientId}),and(blocker_id.eq.${recipientId},blocked_id.eq.${senderId}))`,
      limit: "1",
    }).toString();
    const blockRows = await sbRestGet(
      supabaseUrl,
      serviceRoleKey,
      `user_blocks?${blockQs}`,
    );
    if (blockRows.length > 0) {
      return jsonResponse({ ok: true, skipped: "user_blocked" }, 200);
    }

    // 4. Fetch active, unmuted recipient FCM device tokens
    const tokenQs = new URLSearchParams({
      select: "fcm_token,platform",
      user_id: `eq.${recipientId}`,
      notifications_enabled: "eq.true",
    }).toString();
    const tokenRows = (await sbRestGet(
      supabaseUrl,
      serviceRoleKey,
      `user_device_tokens?${tokenQs}`,
    )) as Array<{ fcm_token?: string; platform?: string }>;

    if (tokenRows.length === 0) {
      return jsonResponse({ ok: true, delivered: 0, skipped: "no_active_tokens" }, 200);
    }

    // 5. Build notification copy & obtain FCM HTTP v1 OAuth2 access token
    const senderProfile = (senderRows[0] ?? null) as { full_name?: string } | null;
    const rawSenderName =
      (senderProfile?.full_name ?? record.sender_name ?? "").trim();
    const senderName =
      rawSenderName && rawSenderName.toLowerCase() !== "unknown"
        ? rawSenderName
        : "ResaleHub Member";
    const listingTitle = (listing.title ?? "Booking").trim();
    const preview = truncatePreview(
      messageText ? `${listingTitle}: ${messageText}` : `New message about ${listingTitle}`,
      120,
    );

    const creds = loadFirebaseCredentials();
    const accessToken = await getGoogleAccessToken(creds);
    const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${creds.projectId}/messages:send`;
    const collapseId = await buildSafeCollapseId(threadId || listingId);

    let delivered = 0;
    let failed = 0;
    let cleanedStale = 0;

    await Promise.all(
      tokenRows.map(async (row) => {
        const token = (row.fcm_token ?? "").trim();
        if (!token) return;
        const isIos = (row.platform ?? "").trim().toLowerCase() === "ios";

        const messagePayload: Record<string, unknown> = {
          token,
          notification: {
            title: `New message from ${senderName}`,
            body: preview,
          },
          data: {
            type: "chat_message",
            thread_id: threadId,
            listing_id: listingId,
            buyer_id: buyerId,
            sender_name: senderName,
          },
        };

        if (isIos) {
          messagePayload.apns = {
            headers: {
              "apns-priority": "10",
              ...(collapseId ? { "apns-collapse-id": collapseId } : {}),
            },
            payload: {
              aps: {
                sound: "default",
                ...(collapseId ? { "thread-id": collapseId } : {}),
              },
            },
          };
        } else {
          messagePayload.android = {
            priority: "HIGH",
            ...(collapseId ? { collapse_key: collapseId } : {}),
            notification: {
              channel_id: "resalehub_chat_messages",
              sound: "default",
              default_sound: true,
              default_vibrate_timings: true,
              notification_priority: "PRIORITY_MAX",
              visibility: "PUBLIC",
              ...(collapseId ? { tag: collapseId } : {}),
            },
          };
        }

        const fcmBody = { message: messagePayload };

        const fcmRes = await fetch(fcmEndpoint, {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(fcmBody),
        });

        if (fcmRes.ok) {
          delivered++;
          return;
        }

        const errText = await fcmRes.text();
        if (
          errText.includes("UNREGISTERED") ||
          errText.includes("registration-token-not-registered") ||
          (fcmRes.status === 400 && errText.includes("Invalid registration"))
        ) {
          cleanedStale++;
          await deleteStaleToken(supabaseUrl, serviceRoleKey, token);
        } else {
          failed++;
          console.error(`[send-chat-push] FCM error (${fcmRes.status}):`, errText);
        }
      }),
    );

    return jsonResponse({ ok: true, delivered, failed, cleanedStale }, 200);
  } catch (err) {
    console.error("[send-chat-push] Unexpected error:", err);
    return jsonResponse({ error: String(err) }, 500);
  }
});
