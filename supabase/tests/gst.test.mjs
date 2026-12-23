// GST: state codes, place of supply, HSN/SAC and a tax rate per line.

import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, o, staff, customer;

before(async () => {
  db = await freshDb();
  o = await db.newBusiness('owner@o.test', 'Orbit Studio');
  staff = await db.addMember(o.user, 'staff@o.test', 'staff');
  customer = (
    await db.query(o.user, `insert into customers (business_id, name, state_code) values ($1, 'Asha', '29') returning id`, [o.business])
  )[0].id;
});
after(() => db.close());

const invoice = async (items, { discount = 0, rate = 18, place = '' } = {}) =>
  (
    await db.query(
      o.user,
      `insert into invoices (business_id, customer_id, due_date, items, discount, tax_rate, place_of_supply)
       values ($1, $2, current_date + 14, $3, $4, $5, $6) returning *`,
      [o.business, customer, JSON.stringify(items), discount, rate, place],
    )
  )[0];

test('states are saved on the business, the customer and each document', async () => {
  await db.query(o.user, `update businesses set state_code = '33'`);
  await db.query(o.user, `update customers set state_code = '27'`);
  const inv = await invoice([{ description: 'Design', quantity: 1, rate: 1000 }], { place: '27' });
  assert.equal(inv.place_of_supply, '27');
  assert.equal((await db.one('select state_code from businesses where id = $1', [o.business])).state_code, '33');
});

test('a state code must be two digits or blank', async () => {
  for (const bad of ['3', 'TN', '333']) {
    await rejects(db.query(o.user, `update businesses set state_code = $1`, [bad]), /check constraint/);
    await rejects(db.query(o.user, `update customers set state_code = $1`, [bad]), /check constraint/);
  }
  await db.query(o.user, `update customers set state_code = ''`);
});

test('staff cannot change the business state', async () => {
  assert.equal((await db.query(staff.user, `update businesses set state_code = '07' returning id`)).length, 0);
});

test('each line is taxed at its own rate, falling back to the document rate', async () => {
  const inv = await invoice([
    { description: 'Design', quantity: 1, rate: 10000, hsn: '998314', tax_rate: 18 },
    { description: 'Books', quantity: 2, rate: 500, hsn: '4901', tax_rate: 0 },
    { description: 'Hosting', quantity: 1, rate: 2000 },
  ]);
  assert.equal(Number(inv.subtotal), 13000);
  assert.equal(Number(inv.tax), 2160); // 1800 on design + 0 on books + 360 on hosting
  assert.equal(Number(inv.total), 15160);
});

test('the discount is shared across lines in proportion before tax', async () => {
  const inv = await invoice(
    [
      { description: 'A', quantity: 1, rate: 8000, tax_rate: 18 },
      { description: 'B', quantity: 1, rate: 2000, tax_rate: 5 },
    ],
    { discount: 1000 },
  );
  // 10% off each line: 7200 at 18% = 1296, 1800 at 5% = 90
  assert.equal(Number(inv.tax), 1386);
  assert.equal(Number(inv.total), 9000 + 1386);
});

test('with no line rates the result is the old subtotal-minus-discount times rate', async () => {
  const inv = await invoice([{ description: 'A', quantity: 3, rate: 1000 }], { discount: 500, rate: 12 });
  assert.equal(Number(inv.tax), 300);
});

test('a bad HSN or line tax rate is refused', async () => {
  for (const extra of [{ hsn: '12' }, { hsn: 'ABCD' }, { hsn: '123456789' }, { tax_rate: 101 }, { tax_rate: -1 }, { tax_rate: 'x' }]) {
    await rejects(invoice([{ description: 'A', quantity: 1, rate: 1, ...extra }]), /HSN|tax rate/);
  }
  await invoice([{ description: 'A', quantity: 1, rate: 1, hsn: '', tax_rate: null }]);
});
