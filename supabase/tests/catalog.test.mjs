// The item catalogue: who can use it, and what it accepts.

import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, o, manager, staff, other;

before(async () => {
  db = await freshDb();
  o = await db.newBusiness('owner@o.test', 'Orbit Studio');
  manager = await db.addMember(o.user, 'manager@o.test', 'manager');
  staff = await db.addMember(o.user, 'staff@o.test', 'staff');
  other = await db.newBusiness('owner@other.test', 'Other Co');
});
after(() => db.close());

const add = (who, business, fields = {}) =>
  db.query(
    who.user ?? who,
    `insert into catalog_items (business_id, name, rate, unit, hsn, tax_rate)
     values ($1, $2, $3, $4, $5, $6) returning *`,
    [business, fields.name ?? 'Logo design', fields.rate ?? 15000, fields.unit ?? 'job', fields.hsn ?? '998314', fields.tax_rate ?? null],
  );

test('the owner and managers add and change catalogue items', async () => {
  const [item] = await add(o, o.business);
  assert.equal(Number(item.rate), 15000);
  await add(manager, o.business, { name: 'Hosting', rate: 500, unit: 'month' });
  await db.query(manager.user, `update catalog_items set rate = 18000 where id = $1`, [item.id]);
  assert.equal(Number((await db.one('select rate from catalog_items where id = $1', [item.id])).rate), 18000);
});

test('staff cannot see or change prices', async () => {
  assert.equal((await db.query(staff.user, 'select * from catalog_items')).length, 0);
  await rejects(add(staff, o.business), /row-level security/);
});

test('another business sees none of it and cannot add to ours', async () => {
  assert.equal((await db.query(other.user, 'select * from catalog_items')).length, 0);
  await rejects(add(other, o.business), /row-level security/);
});

test('bad values are refused', async () => {
  await rejects(add(o, o.business, { name: '  ' }), /check constraint/);
  await rejects(add(o, o.business, { rate: -1 }), /check constraint/);
  await rejects(add(o, o.business, { hsn: '12' }), /check constraint/);
  await rejects(add(o, o.business, { tax_rate: 101 }), /check constraint/);
});

test('items can be archived and deleted', async () => {
  const [item] = await add(o, o.business, { name: 'Old service' });
  await db.query(o.user, `update catalog_items set archived = true where id = $1`, [item.id]);
  await db.query(o.user, `delete from catalog_items where id = $1`, [item.id]);
  assert.equal((await db.query(o.user, `select * from catalog_items where id = $1`, [item.id])).length, 0);
});

test('changes are written to the audit log', async () => {
  const n = await db.one(`select count(*)::int as n from audit_log where table_name = 'catalog_items'`);
  assert.ok(n.n >= 3);
});
