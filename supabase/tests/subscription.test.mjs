// The trial, the lock and billing events.

import { test, before, beforeEach, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, o, staff;
const day = 86400000;
const inDays = (n) => new Date(Date.now() + n * day).toISOString();

before(async () => {
  db = await freshDb();
  o = await db.newBusiness();
  staff = await db.addMember(o.user, 'staff@o.test', 'staff');
  await db.query(o.user, `insert into leads (business_id, name, owner_id) values ($1, 'Kept', $2)`, [
    o.business,
    staff.member,
  ]);
});
beforeEach(() => db.setSubscription(o.business, { state: 'trialing', trial_ends_at: inDays(5), renews_at: null }));
after(() => db.close());

const canWrite = (user) =>
  db.query(user, `insert into leads (business_id, name, owner_id) values ($1, 'x', $2) returning id`, [
    o.business,
    user === o.user ? o.member : staff.member,
  ]);

test('an expired trial locks writes but keeps everything readable', async () => {
  await db.setSubscription(o.business, { trial_ends_at: inDays(-1) });
  assert.equal((await db.query(staff.user, 'select * from leads where name = $1', ['Kept'])).length, 1);
  await rejects(canWrite(o.user), /row-level security/);
  await rejects(canWrite(staff.user), /row-level security/);
  assert.equal((await db.query(o.user, `update leads set name = 'y' returning id`)).length, 0);
  await rejects(db.query(o.user, `select invite_member('N', 'n@o.test', 'staff')`), /locked/);
});

test('alerts can still be marked read while locked', async () => {
  await db.sql(
    `insert into notifications (business_id, member_id, title, key) values ($1, $2, 'Hi', 'locked-read')`,
    [o.business, o.member],
  );
  await db.setSubscription(o.business, { trial_ends_at: inDays(-1) });
  const r = await db.query(o.user, `update notifications set read = true where key = 'locked-read' returning read`);
  assert.deepEqual(r, [{ read: true }]);
});

for (const [state, renews, open] of [
  ['active', inDays(20), true],
  ['pastDue', inDays(-2), true],
  ['cancelled', inDays(3), true],
  ['cancelled', inDays(-1), false],
  ['expired', null, false],
  ['suspended', inDays(20), false],
]) {
  test(`${state}${renews ? ` (period ${renews > new Date().toISOString() ? 'running' : 'over'})` : ''} is ${open ? 'open' : 'locked'}`, async () => {
    await db.setSubscription(o.business, { state, renews_at: renews, trial_ends_at: inDays(-30) });
    if (open) await canWrite(o.user);
    else await rejects(canWrite(o.user), /row-level security/);
  });
}

test('expire_subscriptions records trials and cancelled plans that ran out', async () => {
  await db.setSubscription(o.business, { trial_ends_at: inDays(-1) });
  await db.sql('select private.expire_subscriptions()');
  assert.equal((await db.one('select state from subscriptions')).state, 'expired');
});

test('billing events: only the server may apply them', async () => {
  await rejects(
    db.query(o.user, `select apply_billing_event('evt', 'subscription.activated', $1)`, [o.business]),
    /permission denied/,
  );
});

test('billing events move the subscription and are applied once', async () => {
  const apply = (id, type, end) =>
    db.asService((s) =>
      s.one(`select apply_billing_event($1, $2, $3, $4, $5) as r`, [
        id,
        type,
        o.business,
        end,
        { provider: 'test', subscription_id: 'sub_1' },
      ]),
    );
  assert.equal((await apply('evt_1', 'subscription.activated', inDays(30))).r, 'applied');
  let s = await db.one('select state, provider, provider_subscription_id from subscriptions');
  assert.deepEqual(s, { state: 'active', provider: 'test', provider_subscription_id: 'sub_1' });

  assert.equal((await apply('evt_2', 'payment.failed', null)).r, 'applied');
  assert.equal((await db.one('select state from subscriptions')).state, 'pastDue');

  assert.equal((await apply('evt_1', 'subscription.activated', inDays(30))).r, 'duplicate');
  assert.equal((await db.one('select state from subscriptions')).state, 'pastDue');

  await rejects(apply('evt_3', 'subscription.upgraded', null), /Unknown billing event/);
});

test('people can read but never change their subscription', async () => {
  assert.equal((await db.query(staff.user, 'select state from subscriptions')).length, 1);
  await rejects(db.query(o.user, `update subscriptions set state = 'active'`), /permission denied/);
});
