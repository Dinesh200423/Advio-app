import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { makeHandler, sign, verifySignature, parseEvent, toleranceSeconds } from './handler.ts';
// The real database (PGlite with the migrations), to check the whole path end to end.
// @ts-ignore: plain JS test helper
import { freshDb } from '../../tests/support/db.mjs';

const secret = 'test-secret-which-is-long-enough';
const now = 1_800_000_000;

const post = async (body: unknown, opts: { secret?: string; t?: number; header?: string } = {}) => {
  const raw = typeof body === 'string' ? body : JSON.stringify(body);
  const header = opts.header ?? (await sign(opts.secret ?? secret, raw, opts.t ?? now));
  return new Request('http://local/billing-webhook', {
    method: 'POST',
    headers: { 'X-Advio-Signature': header },
    body: raw,
  });
};

test('signatures: correct, wrong secret, tampered body, stale or missing', async () => {
  const body = '{"a":1}';
  const good = await sign(secret, body, now);
  assert.equal(await verifySignature(secret, good, body, now), true);
  assert.equal(await verifySignature(secret, good, body, now + toleranceSeconds), true);
  assert.equal(await verifySignature(secret, good, body, now + toleranceSeconds + 1), false);
  assert.equal(await verifySignature('other-secret', good, body, now), false);
  assert.equal(await verifySignature(secret, good, '{"a":2}', now), false);
  assert.equal(await verifySignature(secret, null, body, now), false);
  assert.equal(await verifySignature(secret, 't=abc,v1=00', body, now), false);
});

test('parseEvent accepts the neutral format and refuses anything else', () => {
  const e = parseEvent(
    JSON.stringify({
      id: 'evt_1',
      type: 'subscription.renewed',
      business_id: '7f02bcfc-8399-452c-9bf9-f3f364e5472e',
      period_end: '2027-01-23T00:00:00Z',
      provider: 'razorpay',
      secret_field: 'dropped',
    }),
  );
  assert.equal(e.periodEnd, '2027-01-23T00:00:00.000Z');
  assert.deepEqual(e.payload, { provider: 'razorpay' });
  assert.throws(() => parseEvent('nope'), /not JSON/);
  assert.throws(() => parseEvent('{"id":"x","type":"plan.changed","business_id":"7f02bcfc-8399-452c-9bf9-f3f364e5472e"}'), /Unknown event/);
  assert.throws(() => parseEvent('{"id":"x","type":"payment.failed","business_id":"1; drop table"}'), /business_id/);
});

test('the handler refuses unsigned requests without applying anything', async () => {
  let applied = 0;
  const handler = makeHandler({ secret, now: () => now, apply: async () => (applied++, 'applied') });
  const body = { id: 'e', type: 'payment.failed', business_id: '7f02bcfc-8399-452c-9bf9-f3f364e5472e' };
  assert.equal((await handler(await post(body, { secret: 'wrong' }))).status, 401);
  assert.equal((await handler(await post(body, { header: '' }))).status, 401);
  assert.equal((await handler(new Request('http://local', { method: 'GET' }))).status, 405);
  assert.equal(applied, 0);
});

test('a missing secret is a server error, never an open door', async () => {
  const handler = makeHandler({ secret: '', now: () => now, apply: async () => 'applied' });
  assert.equal((await handler(await post({}))).status, 500);
});

describeWithDb();

function describeWithDb() {
  let db: any, o: any;
  before(async () => {
    db = await freshDb();
    o = await db.newBusiness();
  });
  after(() => db.close());

  test('end to end: a signed event activates the subscription, a retry is ignored', async () => {
    const handler = makeHandler({
      secret,
      now: () => now,
      apply: (e) =>
        db
          .asService((s: any) =>
            s.one('select apply_billing_event($1, $2, $3, $4, $5) as r', [e.id, e.type, e.businessId, e.periodEnd, e.payload]),
          )
          .then((r: any) => r.r),
    });
    const body = {
      id: 'evt_live_1',
      type: 'subscription.activated',
      business_id: o.business,
      period_end: '2027-02-01T00:00:00Z',
      provider: 'test',
    };
    const first = await handler(await post(body));
    assert.equal(first.status, 200);
    assert.deepEqual(await first.json(), { result: 'applied' });
    const sub = await db.one('select state, renews_at from subscriptions where business_id = $1', [o.business]);
    assert.equal(sub.state, 'active');
    assert.equal(new Date(sub.renews_at).toISOString(), '2027-02-01T00:00:00.000Z');

    const retry = await handler(await post(body));
    assert.deepEqual(await retry.json(), { result: 'duplicate' });
  });
}
