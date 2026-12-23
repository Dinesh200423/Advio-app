// What each role may see and do, and the team rules.

import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, owner, admin, manager, staff, other;
let custMine, custTheirs, projMine, projTheirs, leadMine, leadTheirs, taskMine, taskTheirs;

before(async () => {
  db = await freshDb();
  owner = await db.newBusiness('owner@o.test');
  admin = await db.addMember(owner.user, 'admin@o.test', 'admin');
  manager = await db.addMember(owner.user, 'manager@o.test', 'manager');
  staff = await db.addMember(owner.user, 'staff@o.test', 'staff');
  other = await db.addMember(owner.user, 'other@o.test', 'staff');

  const bid = owner.business;
  const q = (sql, p) => db.query(owner.user, sql, p).then((r) => r[0].id);
  custMine = await q(`insert into customers (business_id, name) values ($1, 'Mine') returning id`, [bid]);
  custTheirs = await q(`insert into customers (business_id, name) values ($1, 'Theirs') returning id`, [bid]);
  projMine = await q(
    `insert into projects (business_id, customer_id, name, owner_id) values ($1, $2, 'P mine', $3) returning id`,
    [bid, custMine, staff.member],
  );
  projTheirs = await q(
    `insert into projects (business_id, customer_id, name, owner_id) values ($1, $2, 'P theirs', $3) returning id`,
    [bid, custTheirs, other.member],
  );
  leadMine = await q(`insert into leads (business_id, name, owner_id) values ($1, 'L mine', $2) returning id`, [bid, staff.member]);
  leadTheirs = await q(`insert into leads (business_id, name, owner_id) values ($1, 'L theirs', $2) returning id`, [bid, other.member]);
  taskMine = await q(`insert into tasks (business_id, title, assignee_id) values ($1, 'T mine', $2) returning id`, [bid, staff.member]);
  taskTheirs = await q(`insert into tasks (business_id, title, assignee_id) values ($1, 'T theirs', $2) returning id`, [bid, other.member]);
  await db.query(
    owner.user,
    `insert into expenses (business_id, title, amount) values ($1, 'Hosting', 500)`,
    [bid],
  );
});
after(() => db.close());

const names = (rows) => rows.map((r) => r.name ?? r.title).sort();

test('invited people are linked to their login when they sign up', async () => {
  const m = await db.one('select user_id, role from members where id = $1', [staff.member]);
  assert.equal(m.user_id, staff.user);
  assert.equal(m.role, 'staff');
});

test('an unconfirmed login is not linked until the email is confirmed', async () => {
  const id = (await db.query(owner.user, `select invite_member('Late', 'late@o.test', 'staff') as id`))[0].id;
  const user = await db.signUp('late@o.test', { confirmed: false });
  assert.equal((await db.one('select user_id from members where id = $1', [id])).user_id, null);
  await db.sql('update auth.users set email_confirmed_at = now() where id = $1', [user]);
  assert.equal((await db.one('select user_id from members where id = $1', [id])).user_id, user);
});

test('owner, admin and manager see everything', async () => {
  for (const who of [owner, admin, manager]) {
    assert.equal((await db.query(who.user, 'select * from leads')).length, 2);
    assert.equal((await db.query(who.user, 'select * from tasks')).length, 2);
    assert.equal((await db.query(who.user, 'select * from customers')).length, 2);
    assert.equal((await db.query(who.user, 'select * from expenses')).length, 1);
  }
});

test('staff see only their own leads, tasks, projects and the customers behind them', async () => {
  assert.deepEqual(names(await db.query(staff.user, 'select name from leads')), ['L mine']);
  assert.deepEqual(names(await db.query(staff.user, 'select title from tasks')), ['T mine']);
  assert.deepEqual(names(await db.query(staff.user, 'select name from projects')), ['P mine']);
  assert.deepEqual(names(await db.query(staff.user, 'select name from customers')), ['Mine']);
});

test('a task in someone else\'s project lets staff see that project', async () => {
  await db.query(owner.user, `update tasks set project_id = $1 where id = $2`, [projTheirs, taskMine]);
  assert.deepEqual(names(await db.query(staff.user, 'select name from projects')), ['P mine', 'P theirs']);
  await db.query(owner.user, `update tasks set project_id = null where id = $1`, [taskMine]);
});

test('staff see no money', async () => {
  for (const t of ['quotations', 'invoices', 'payments', 'expenses']) {
    assert.equal((await db.query(staff.user, `select * from ${t}`)).length, 0, t);
  }
  await rejects(
    db.query(staff.user, `insert into expenses (business_id, title, amount) values ($1, 'x', 1)`, [owner.business]),
    /row-level security/,
  );
});

test('staff can add leads only for themselves', async () => {
  await db.query(staff.user, `insert into leads (business_id, name, owner_id) values ($1, 'New one', $2)`, [
    owner.business,
    staff.member,
  ]);
  await rejects(
    db.query(staff.user, `insert into leads (business_id, name, owner_id) values ($1, 'For other', $2)`, [
      owner.business,
      other.member,
    ]),
    /row-level security/,
  );
  await rejects(
    db.query(staff.user, `update leads set owner_id = $1 where id = $2`, [other.member, leadMine]),
    /row-level security/,
  );
});

test('staff cannot change or delete what is not theirs', async () => {
  assert.equal((await db.query(staff.user, `update leads set name = 'x' where id = $1 returning id`, [leadTheirs])).length, 0);
  assert.equal((await db.query(staff.user, `update tasks set title = 'x' where id = $1 returning id`, [taskTheirs])).length, 0);
  assert.equal((await db.query(staff.user, `delete from tasks where id = $1 returning id`, [taskMine])).length, 0);
  assert.equal((await db.query(staff.user, `update customers set name = 'x' returning id`)).length, 0);
  assert.equal((await db.query(staff.user, `update projects set name = 'x' returning id`)).length, 0);
});

test('staff can move their own tasks along', async () => {
  const r = await db.query(staff.user, `update tasks set status = 'inProgress' where id = $1 returning status`, [taskMine]);
  assert.deepEqual(r, [{ status: 'inProgress' }]);
});

test('staff cannot use a task to reach other customers or projects', async () => {
  await rejects(
    db.query(staff.user, `update tasks set customer_id = $1 where id = $2`, [custTheirs, taskMine]),
    /your own customers/,
  );
  await rejects(
    db.query(staff.user, `insert into tasks (business_id, title, assignee_id, project_id) values ($1, 'x', $2, $3)`, [
      owner.business,
      staff.member,
      projTheirs,
    ]),
    /your own projects/,
  );
  await db.query(staff.user, `update tasks set customer_id = $1 where id = $2`, [custMine, taskMine]);
});

test('timelines follow the record: staff add notes only where they can see', async () => {
  await db.query(staff.user, `insert into activities (business_id, lead_id, body, by_id) values ($1, $2, 'Called', $3)`, [
    owner.business,
    leadMine,
    staff.member,
  ]);
  await rejects(
    db.query(staff.user, `insert into activities (business_id, lead_id, body, by_id) values ($1, $2, 'Peek', $3)`, [
      owner.business,
      leadTheirs,
      staff.member,
    ]),
    /row-level security/,
  );
  await rejects(
    db.query(staff.user, `insert into activities (business_id, lead_id, body, by_id) values ($1, $2, 'Forged', $3)`, [
      owner.business,
      leadMine,
      other.member,
    ]),
    /row-level security/,
  );
  assert.equal((await db.query(other.user, 'select * from activities')).length, 0);
  assert.equal((await db.query(manager.user, 'select * from activities')).length, 1);
});

test('only owner and admin change business settings', async () => {
  await db.query(admin.user, `update businesses set phone = '123'`);
  assert.equal((await db.query(manager.user, `update businesses set phone = '9' returning id`)).length, 0);
  assert.equal((await db.query(staff.user, `update businesses set phone = '9' returning id`)).length, 0);
});

test('team: owner and admin add people within their reach', async () => {
  await db.query(admin.user, `select invite_member('M2', 'm2@o.test', 'manager')`);
  await rejects(db.query(admin.user, `select invite_member('A2', 'a2@o.test', 'admin')`), /cannot add/);
  await rejects(db.query(owner.user, `select invite_member('O2', 'o2@o.test', 'owner')`), /cannot add/);
  await rejects(db.query(manager.user, `select invite_member('S2', 's2@o.test', 'staff')`), /cannot add/);
  await rejects(db.query(staff.user, `select invite_member('S3', 's3@o.test', 'staff')`), /cannot add/);
  await rejects(
    db.query(owner.user, `select invite_member('Dup', 'STAFF@o.test', 'staff')`),
    /duplicate key/,
  );
});

test('team: nobody changes their own role, and the owner cannot be demoted', async () => {
  await rejects(db.query(admin.user, `update members set role = 'manager' where id = $1`, [admin.member]), /your own role/);
  await rejects(db.query(owner.user, `update members set role = 'admin' where id = $1`, [owner.member]), /your own role/);
  await rejects(db.query(admin.user, `update members set active = false where id = $1`, [owner.member]), /owner/);
  await rejects(db.query(owner.user, `update members set role = 'owner' where id = $1`, [admin.member]), /owner/);
});

test('team: admins manage managers and staff only', async () => {
  await db.query(admin.user, `update members set role = 'manager' where id = $1`, [other.member]);
  await db.query(admin.user, `update members set role = 'staff' where id = $1`, [other.member]);
  await rejects(db.query(admin.user, `update members set role = 'admin' where id = $1`, [other.member]), /cannot change/);
  const admin2 = await db.addMember(owner.user, 'admin2@o.test', 'admin');
  await rejects(db.query(admin.user, `update members set name = 'X' where id = $1`, [admin2.member]), /cannot change/);
  await db.query(owner.user, `update members set role = 'manager' where id = $1`, [admin2.member]);
});

test('team: managers and staff edit only their own profile', async () => {
  await db.query(staff.user, `update members set name = 'Sam', phone = '999' where id = $1`, [staff.member]);
  assert.equal((await db.query(staff.user, `update members set name = 'x' where id = $1 returning id`, [other.member])).length, 0);
  assert.equal((await db.query(manager.user, `update members set name = 'x' where id = $1 returning id`, [other.member])).length, 0);
  await rejects(db.query(staff.user, `update members set email = 'new@o.test' where id = $1`, [staff.member]), /permission denied/);
});

test('a deactivated person loses access at once', async () => {
  await db.query(owner.user, `update members set active = false where id = $1`, [other.member]);
  assert.equal((await db.query(other.user, 'select * from leads')).length, 0);
  assert.equal((await db.query(other.user, 'select * from businesses')).length, 0);
  await db.query(owner.user, `update members set active = true where id = $1`, [other.member]);
  assert.equal((await db.query(other.user, 'select * from leads')).length, 1);
});

test('convert_lead: the lead owner or a manager turns a lead into a customer, once', async () => {
  const cid = (await db.query(staff.user, `select convert_lead($1) as id`, [leadMine]))[0].id;
  const again = (await db.query(staff.user, `select convert_lead($1) as id`, [leadMine]))[0].id;
  assert.equal(again, cid);
  const lead = await db.one('select stage, customer_id, follow_up from leads where id = $1', [leadMine]);
  assert.deepEqual(lead, { stage: 'won', customer_id: cid, follow_up: null });
  assert.ok((await db.query(staff.user, 'select name from customers where id = $1', [cid])).length === 1);
  const notes = await db.sql('select body from activities where lead_id = $1 order by at', [leadMine]);
  assert.ok(notes.some((n) => n.body === 'Converted to customer'));
  await rejects(db.query(staff.user, `select convert_lead($1)`, [leadTheirs]), /not found/);
});
