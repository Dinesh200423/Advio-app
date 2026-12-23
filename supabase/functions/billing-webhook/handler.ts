// Receives subscription events from the payment provider and applies them to the business.
//
// The provider is not chosen yet, so this accepts one neutral format. When a provider is picked,
// a small adapter maps its events to this shape (or the provider is pointed at a relay that does).
//
//   POST body: { "id": "evt_123", "type": "subscription.activated", "business_id": "<uuid>",
//                "period_end": "2027-01-23T00:00:00Z", "provider": "razorpay",
//                "customer_id": "...", "subscription_id": "..." }
//   Header:    X-Advio-Signature: t=<unix seconds>,v1=<hex HMAC-SHA256 of "<t>.<raw body>">
//
// Types: subscription.activated, subscription.renewed, payment.failed, subscription.cancelled,
//        subscription.expired, subscription.suspended.

import { HttpError, json, toResponse } from '../_shared/http.ts';

export const eventTypes = new Set([
  'subscription.activated',
  'subscription.renewed',
  'payment.failed',
  'subscription.cancelled',
  'subscription.expired',
  'subscription.suspended',
]);

/** Signatures older than this are refused, so a captured request cannot be replayed later. */
export const toleranceSeconds = 300;

const encoder = new TextEncoder();

async function hmacHex(secret: string, message: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = new Uint8Array(await crypto.subtle.sign('HMAC', key, encoder.encode(message)));
  return Array.from(sig, (b) => b.toString(16).padStart(2, '0')).join('');
}

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

export async function sign(secret: string, body: string, timestamp: number): Promise<string> {
  return `t=${timestamp},v1=${await hmacHex(secret, `${timestamp}.${body}`)}`;
}

export async function verifySignature(
  secret: string,
  header: string | null,
  body: string,
  nowSeconds: number,
): Promise<boolean> {
  if (!header) return false;
  const parts = Object.fromEntries(
    header.split(',').map((p) => {
      const i = p.indexOf('=');
      return [p.slice(0, i).trim(), p.slice(i + 1).trim()];
    }),
  );
  const t = Number(parts.t);
  if (!Number.isInteger(t) || !parts.v1) return false;
  if (Math.abs(nowSeconds - t) > toleranceSeconds) return false;
  return timingSafeEqual(await hmacHex(secret, `${t}.${body}`), parts.v1);
}

export type BillingEvent = {
  id: string;
  type: string;
  businessId: string;
  periodEnd: string | null;
  payload: Record<string, unknown>;
};

const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function parseEvent(raw: string): BillingEvent {
  let b: Record<string, unknown>;
  try {
    b = JSON.parse(raw);
  } catch {
    throw new HttpError(400, 'Body is not JSON.');
  }
  if (typeof b !== 'object' || b === null) throw new HttpError(400, 'Body must be an object.');
  if (typeof b.id !== 'string' || b.id.length < 1 || b.id.length > 200) throw new HttpError(400, 'Missing event id.');
  if (typeof b.type !== 'string' || !eventTypes.has(b.type)) throw new HttpError(400, 'Unknown event type.');
  if (typeof b.business_id !== 'string' || !uuidPattern.test(b.business_id)) {
    throw new HttpError(400, 'Missing business_id.');
  }
  let periodEnd: string | null = null;
  if (b.period_end != null) {
    if (typeof b.period_end !== 'string' || Number.isNaN(Date.parse(b.period_end))) {
      throw new HttpError(400, 'period_end must be a date.');
    }
    periodEnd = new Date(b.period_end).toISOString();
  }
  const payload: Record<string, unknown> = {};
  for (const k of ['provider', 'customer_id', 'subscription_id']) {
    if (typeof b[k] === 'string') payload[k] = b[k];
  }
  return { id: b.id, type: b.type, businessId: b.business_id, periodEnd, payload };
}

export interface WebhookDeps {
  secret: string;
  now(): number; // unix seconds
  /** Calls apply_billing_event() with the service role. */
  apply(event: BillingEvent): Promise<'applied' | 'duplicate'>;
}

export function makeHandler(deps: WebhookDeps) {
  return async (req: Request): Promise<Response> => {
    try {
      if (req.method !== 'POST') throw new HttpError(405, 'Use POST.');
      if (!deps.secret) throw new Error('BILLING_WEBHOOK_SECRET is not set');
      const raw = await req.text();
      const ok = await verifySignature(deps.secret, req.headers.get('X-Advio-Signature'), raw, deps.now());
      if (!ok) throw new HttpError(401, 'Bad signature.');
      const event = parseEvent(raw);
      const result = await deps.apply(event);
      return json(200, { result });
    } catch (e) {
      return toResponse(e);
    }
  };
}
