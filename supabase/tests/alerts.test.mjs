// Alerts the server creates, and the audit trail.

import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, o, admin, staff, customer;

const inbox = (member) =>
  db.sql('select title, body, route, key, read from notifications where member_id = $1 order by at, title', [member]);

before(async () => {
  db = await freshDb();
  o = await db.newBusiness();
  admin = await db.addMember(o.user, 'admin@o.test', 'admin');
  staff = await db.addMember(o.user, 'staff@o.test', 'staff');
  customer = (
    await db.query(o.user, `insert into customers (business_id, name, company) values ($1, 'Asha', 'Asha Photography') returning id`, [o.business])
  )[0].id;
});
after(() => db.close());

test('assigning a lead or task alerts the person, but not when you assign yourself', async () => {
  const lead = (
    await db.query(o.user, `insert into leads (business_id, name, company, owner_id) values ($1, 'Ravi', 'Kite', $2) returning id`, [o.business, staff.member])
  )[0].id;
  await db.query(o.user, `insert into tasks (business_id, title, assignee_id) values ($1, 'Call back', $2)`, [o.business, o.member]);
  const mine = await inbox(staff.member);
  assert.equal(mine.length, 1);
  assert.equal(mine[0].title, 'A lead was assigned to you');
  assert.equal(mine[0].body, 'Ravi, Kite');
  assert.equal(mine[0].route, `/leads/${lead}`);
  assert.equal((await inbox(o.member)).length, 0);
});

test('invoices issued and payments recorded alert owners and admins except whoever did it', async () => {
  const inv = (
    await db.query(o.user, `insert into invoices (business_id, customer_id, due_date, items, status) values ($1, $2, current_date + 7, '[{"description":"Site","quantity":1,"rate":25000}]', 'issued') returning id, number`, [o.business, customer])
  )[0];
  await db.query(o.user, `insert into payments (business_id, invoice_id, amount) values ($1, $2, 12500)`, [o.business, inv.id]);
  const titles = (await inbox(admin.member)).map((n) => n.title);
  assert.deepEqual(titles.sort(), [`Invoice ${inv.number} was issued`, 'Payment of INR 12,500.00 recorded'].sort());
  assert.equal((await inbox(o.member)).length, 0);
  assert.equal((await inbox(staff.member)).length, 1, 'staff get no money alerts');
});

test('a quotation decision alerts managers once', async () => {
  const q = (
    await db.query(admin.user, `insert into quotations (business_id, customer_id, valid_until, status) values ($1, $2, current_date + 7, 'sent') returning id, number`, [o.business, customer])
  )[0];
  await db.query(admin.user, `update quotations set status = 'accepted' where id = $1`, [q.id]);
  await db.query(admin.user, `update quotations set status = 'accepted', terms = 'x' where id = $1`, [q.id]);
  const owners = (await inbox(o.member)).filter((n) => n.key === `quotation-accepted:${q.id}`);
  assert.equal(owners.length, 1);
  assert.equal(owners[0].title, `Quotation ${q.number} was accepted`);
  assert.equal(owners[0].body, 'Asha Photography');
});

test('due alerts: tasks, follow-ups, overdue invoices and the trial, each once', async () => {
  await db.query(o.user, `insert into tasks (business_id, title, assignee_id, due) values ($1, 'Today', $2, current_date), ($1, 'Late', $2, current_date - 2), ($1, 'Done late', $2, current_date - 2)`, [o.business, staff.member]);
  await db.query(o.user, `update tasks set status = 'completed' where title = 'Done late'`);
  await db.query(o.user, `insert into leads (business_id, name, owner_id, follow_up) values ($1, 'Follow me', $2, current_date - 1), ($1, 'Lost one', $2, current_date - 1)`, [o.business, staff.member]);
  await db.query(o.user, `update leads set stage = 'lost' where name = 'Lost one'`);
  await db.sql(`insert into invoices (business_id, customer_id, issue_date, due_date, items, status) values ($1, $2, current_date - 30, current_date - 1, '[{"description":"Old","quantity":1,"rate":100}]', 'issued')`, [o.business, customer]);
  await db.setSubscription(o.business, { trial_ends_at: new Date(Date.now() + 2.5 * 86400000).toISOString() });

  await db.sql('select private.sync_due_alerts()');
  await db.sql('select private.sync_due_alerts()');

  const staffTitles = (await inbox(staff.member)).map((n) => `${n.title}: ${n.body}`);
  assert.ok(staffTitles.includes('Task due today: Today'));
  assert.ok(staffTitles.includes('Task overdue: Late'));
  assert.ok(staffTitles.includes('Follow-up due: Follow me'));
  const dueOnly = staffTitles.filter((t) => !t.startsWith('A task was assigned') && !t.startsWith('A lead was assigned'));
  assert.ok(!dueOnly.some((t) => t.includes('Done late') || t.includes('Lost one')), dueOnly.join('\n'));
  assert.equal(staffTitles.length, new Set(staffTitles).size, 'no duplicates');

  const ownerTitles = (await inbox(o.member)).map((n) => n.title);
  assert.ok(ownerTitles.some((t) => /^Invoice INV-\d+ is overdue$/.test(t)));
  assert.ok(ownerTitles.includes('Your free trial ends in 3 days'));
  assert.ok(!(await inbox(admin.member)).some((n) => n.title.includes('trial')));
});

test('people see and clear only their own alerts, and can only change "read"', async () => {
  const mine = await db.query(staff.user, 'select member_id from notifications');
  assert.ok(mine.length > 0 && mine.every((n) => n.member_id === staff.member));
  await rejects(db.query(staff.user, `update notifications set title = 'x'`), /permission denied/);
  await db.query(staff.user, `update notifications set read = true`);
  assert.ok((await inbox(staff.member)).every((n) => n.read));
  assert.equal((await db.query(staff.user, `update notifications set read = false where member_id = $1 returning id`, [o.member])).length, 0);
  await rejects(
    db.query(staff.user, `insert into notifications (business_id, member_id, title) values ($1, $2, 'Fake')`, [o.business, o.member]),
    /permission denied/,
  );
});

test('the audit trail records who changed what, readable by owner and admin only', async () => {
  const lead = (
    await db.query(admin.user, `insert into leads (business_id, name) values ($1, 'Audited') returning id`, [o.business])
  )[0].id;
  await db.query(admin.user, `update leads set stage = 'contacted', value = 5000 where id = $1`, [lead]);
  const trail = await db.query(o.user, `select action, actor_user_id, changes from audit_log where row_id = $1 order by id`, [lead]);
  assert.deepEqual(trail.map((t) => t.action), ['insert', 'update']);
  assert.equal(trail[1].actor_user_id, admin.user);
  assert.deepEqual(trail[1].changes, { stage: 'contacted', value: 5000 });
  assert.equal((await db.query(staff.user, 'select * from audit_log')).length, 0);
  await rejects(db.query(o.user, `delete from audit_log`), /permission denied/);
});

test('devices register push tokens for their own login only', async () => {
  await db.query(staff.user, `insert into device_tokens (token, user_id, platform) values ('token-abcdef-123', $1, 'android')`, [staff.user]);
  await rejects(
    db.query(staff.user, `insert into device_tokens (token, user_id, platform) values ('token-zzzzzz-123', $1, 'ios')`, [o.user]),
    /row-level security/,
  );
  assert.equal((await db.query(o.user, 'select * from device_tokens')).length, 0);
});
