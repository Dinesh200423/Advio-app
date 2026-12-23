// Each business's data stays inside that business.

import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, a, b;

before(async () => {
  db = await freshDb();
  a = await db.newBusiness('asha@a.test', 'Asha Studio');
  b = await db.newBusiness('bala@b.test', 'Bala Builds');
  await db.as(a.user, (s) =>
    s.sql(`insert into customers (business_id, name) values ($1, 'A customer')`, [a.business]),
  );
  await db.as(b.user, (s) =>
    s.sql(`insert into leads (business_id, name) values ($1, 'B lead')`, [b.business]),
  );
});
after(() => db.close());

test('create_business makes the caller owner, with a 7-day trial', async () => {
  const m = await db.one('select role, active, email from members where id = $1', [a.member]);
  assert.deepEqual(m, { role: 'owner', active: true, email: 'asha@a.test' });
  const s = await db.one(
    `select state, round(extract(epoch from trial_ends_at - now()) / 86400) as days
     from subscriptions where business_id = $1`,
    [a.business],
  );
  assert.equal(s.state, 'trialing');
  assert.equal(Number(s.days), 7);
});

test('an account can only have one business', async () => {
  await rejects(
    db.as(a.user, (s) => s.sql(`select create_business('Second')`)),
    /already belongs to a business/,
  );
});

test('signed-out callers cannot create a business', async () => {
  await rejects(db.asAnon((s) => s.sql(`select create_business('X')`)), /permission denied/);
});

test('people only see their own business and its records', async () => {
  const seen = await db.query(a.user, 'select name from businesses');
  assert.deepEqual(seen, [{ name: 'Asha Studio' }]);
  assert.equal((await db.query(a.user, 'select * from leads')).length, 0);
  assert.equal((await db.query(a.user, 'select * from members')).length, 1);
  assert.equal((await db.query(b.user, 'select * from customers')).length, 0);
  assert.equal((await db.query(b.user, 'select * from leads')).length, 1);
});

test('nobody can write into another business', async () => {
  await rejects(
    db.as(a.user, (s) =>
      s.sql(`insert into leads (business_id, name) values ($1, 'sneaky')`, [b.business]),
    ),
    /row-level security/,
  );
  const changed = await db.query(a.user, `update leads set name = 'hacked' returning id`);
  assert.equal(changed.length, 0);
  assert.equal((await db.one('select name from leads')).name, 'B lead');
});

test('a record cannot point at another business by id', async () => {
  const bCustomer = await db.one(
    `insert into customers (business_id, name) values ($1, 'B customer') returning id`,
    [b.business],
  );
  await rejects(
    db.as(a.user, (s) =>
      s.sql(
        `insert into projects (business_id, customer_id, name) values ($1, $2, 'Cross')`,
        [a.business, bCustomer.id],
      ),
    ),
    /foreign key/,
  );
});

test('signed-out visitors see nothing', async () => {
  for (const table of ['businesses', 'members', 'leads', 'customers', 'invoices', 'subscriptions']) {
    await rejects(db.asAnon((s) => s.sql(`select * from ${table}`)), /permission denied/);
  }
});

test('server-only tables are closed to the app', async () => {
  await rejects(db.query(a.user, 'select * from document_counters'), /permission denied/);
  await rejects(db.query(a.user, 'select * from billing_events'), /permission denied/);
  await rejects(
    db.query(a.user, `update subscriptions set state = 'active'`),
    /permission denied/,
  );
});

test('the business name and settings are validated', async () => {
  await rejects(
    db.query(a.user, `update businesses set quote_prefix = 'TOO-LONG1'`),
    /check constraint/,
  );
  await rejects(db.query(a.user, `update businesses set tax_rate = 150`), /check constraint/);
  await db.query(a.user, `update businesses set quote_prefix = 'EST', tax_rate = 18`);
  assert.equal((await db.one('select quote_prefix from businesses where id = $1', [a.business])).quote_prefix, 'EST');
});
