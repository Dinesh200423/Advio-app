// Tax numbers, payment details and the logo.

import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, o, admin, manager, staff, other;

before(async () => {
  db = await freshDb();
  o = await db.newBusiness('owner@o.test', 'Orbit Studio');
  admin = await db.addMember(o.user, 'admin@o.test', 'admin');
  manager = await db.addMember(o.user, 'manager@o.test', 'manager');
  staff = await db.addMember(o.user, 'staff@o.test', 'staff');
  other = await db.newBusiness('owner@other.test', 'Other Co');
});
after(() => db.close());

const logo = (user, business, file = 'logo-1.png') =>
  db.query(user, `insert into storage.objects (bucket_id, name) values ('logos', $1) returning name`, [`${business}/${file}`]);

test('the owner and admins save the GST number, payment details and logo path', async () => {
  await db.query(o.user, `update businesses set tax_id = '33ABCDE1234F1Z5', payment_details = 'UPI: orbit@okbank', logo_path = $1`, [`${o.business}/logo-1.png`]);
  await db.query(admin.user, `update businesses set tax_id = '33ABCDE1234F1Z6'`);
  const b = await db.one('select tax_id, payment_details, logo_path from businesses where id = $1', [o.business]);
  assert.deepEqual(b, { tax_id: '33ABCDE1234F1Z6', payment_details: 'UPI: orbit@okbank', logo_path: `${o.business}/logo-1.png` });
});

test('managers and staff cannot change them, but everyone in the business reads them', async () => {
  for (const who of [manager, staff]) {
    assert.equal((await db.query(who.user, `update businesses set tax_id = 'X' returning id`)).length, 0);
    assert.equal((await db.query(who.user, 'select tax_id from businesses'))[0].tax_id, '33ABCDE1234F1Z6');
  }
});

test('the logo path must point inside the business own folder', async () => {
  await rejects(db.query(o.user, `update businesses set logo_path = $1`, [`${other.business}/logo.png`]), /check constraint/);
  await rejects(db.query(o.user, `update businesses set logo_path = '../../x.png'`), /check constraint/);
  await db.query(o.user, `update businesses set logo_path = null`);
});

test('tax numbers and payment details have sensible limits', async () => {
  await rejects(db.query(o.user, `update businesses set tax_id = $1`, ['A'.repeat(31)]), /check constraint/);
  await rejects(db.query(o.user, `update businesses set payment_details = $1`, ['x'.repeat(1001)]), /check constraint/);
});

test('customers carry their own tax number, for business-to-business invoices', async () => {
  const c = (await db.query(manager.user, `insert into customers (business_id, name, tax_id) values ($1, 'Kite Co', '29ABCDE1234F1Z5') returning id, tax_id`, [o.business]))[0];
  assert.equal(c.tax_id, '29ABCDE1234F1Z5');
  await db.query(manager.user, `update customers set tax_id = '' where id = $1`, [c.id]);
  assert.equal((await db.one('select tax_id from customers where id = $1', [c.id])).tax_id, '');
});

test('logos: owner and admin upload to their own folder', async () => {
  assert.equal((await logo(o.user, o.business, 'logo-a.png')).length, 1);
  assert.equal((await logo(admin.user, o.business, 'logo-b.png')).length, 1);
});

test('logos: nobody else writes, and nobody writes into another business folder', async () => {
  for (const who of [manager, staff]) {
    await rejects(logo(who.user, o.business, `by-${who === manager ? 'm' : 's'}.png`), /row-level security/);
  }
  await rejects(logo(o.user, other.business, 'planted.png'), /row-level security/);
  await rejects(logo(o.user, 'not-a-business', 'x.png'), /row-level security/);
});

test('logos: everyone in the business reads them, other businesses and visitors do not', async () => {
  for (const who of [o, admin, manager, staff]) {
    const names = (await db.query(who.user, `select name from storage.objects where bucket_id = 'logos'`)).map((r) => r.name);
    assert.ok(names.includes(`${o.business}/logo-a.png`), 'sees the logo');
    assert.ok(names.every((n) => n.startsWith(`${o.business}/`)));
  }
  assert.equal((await db.query(other.user, `select * from storage.objects`)).length, 0);
  await rejects(db.asAnon((s) => s.sql(`select * from storage.objects`)), /permission denied/);
});

test('logos: only owner and admin remove them', async () => {
  assert.equal((await db.query(staff.user, `delete from storage.objects where name = $1 returning name`, [`${o.business}/logo-a.png`])).length, 0);
  assert.equal((await db.query(manager.user, `delete from storage.objects where name = $1 returning name`, [`${o.business}/logo-a.png`])).length, 0);
  assert.equal((await db.query(admin.user, `delete from storage.objects where name = $1 returning name`, [`${o.business}/logo-a.png`])).length, 1);
});

test('logos: a locked workspace cannot change its logo, but still reads it', async () => {
  await db.setSubscription(o.business, { trial_ends_at: new Date(Date.now() - 86400000).toISOString() });
  await rejects(logo(o.user, o.business, 'late.png'), /row-level security/);
  assert.equal((await db.query(o.user, `delete from storage.objects where name = $1 returning name`, [`${o.business}/logo-b.png`])).length, 0);
  assert.ok((await db.query(staff.user, `select name from storage.objects`)).length >= 1);
});

test('the logos bucket is private, small and images only', async () => {
  const b = await db.one(`select public, file_size_limit, allowed_mime_types from storage.buckets where id = 'logos'`);
  assert.equal(b.public, false);
  assert.equal(Number(b.file_size_limit), 1048576);
  assert.deepEqual(b.allowed_mime_types, ['image/png', 'image/jpeg', 'image/webp']);
});
