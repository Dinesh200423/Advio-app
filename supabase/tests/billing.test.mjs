// Quotations, invoices and payments: totals, numbering and the rules around money.

import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { freshDb, rejects } from './support/db.mjs';

let db, o, customer;

const items = (...rows) => JSON.stringify(rows.map(([description, quantity, rate]) => ({ description, quantity, rate })));

async function newInvoice(fields = {}) {
  const f = { items: items(['Design', 2, 5000]), discount: 0, tax_rate: 0, status: 'draft', ...fields };
  return (
    await db.query(
      o.user,
      `insert into invoices (business_id, customer_id, due_date, items, discount, tax_rate, status)
       values ($1, $2, current_date + 14, $3, $4, $5, $6) returning *`,
      [o.business, customer, f.items, f.discount, f.tax_rate, f.status],
    )
  )[0];
}

before(async () => {
  db = await freshDb();
  o = await db.newBusiness();
  customer = (
    await db.query(o.user, `insert into customers (business_id, name) values ($1, 'Asha') returning id`, [o.business])
  )[0].id;
});
after(() => db.close());

test('totals are worked out by the database, tax after discount', async () => {
  const inv = await newInvoice({ items: items(['Design', 2, 5000], ['Hosting', 1, 2000]), discount: 1000, tax_rate: 18 });
  assert.equal(Number(inv.subtotal), 12000);
  assert.equal(Number(inv.tax), 1980);
  assert.equal(Number(inv.total), 12980);
  const changed = (
    await db.query(o.user, `update invoices set discount = 0 where id = $1 returning total`, [inv.id])
  )[0];
  assert.equal(Number(changed.total), 14160);
});

test('a discount bigger than the subtotal never makes a negative total', async () => {
  const inv = await newInvoice({ items: items(['Tiny', 1, 100]), discount: 500, tax_rate: 18 });
  assert.equal(Number(inv.total), 0);
});

test('clients cannot set totals or numbers themselves', async () => {
  await rejects(
    db.query(o.user, `update invoices set total = 1`),
    /permission denied/,
  );
  await rejects(db.query(o.user, `update quotations set number = 'X-1'`), /permission denied/);
});

test('bad line items are refused', async () => {
  for (const bad of [
    '{}',
    '[{"description":"","quantity":1,"rate":1}]',
    '[{"description":"x","quantity":0,"rate":1}]',
    '[{"description":"x","quantity":1,"rate":-5}]',
    '[{"description":"x","quantity":"2","rate":1}]',
  ]) {
    await rejects(newInvoice({ items: bad }), /line item/i);
  }
});

test('numbers follow the business prefix and never repeat', async () => {
  const q1 = (
    await db.query(o.user, `insert into quotations (business_id, customer_id, valid_until) values ($1, $2, current_date + 7) returning number`, [o.business, customer])
  )[0];
  await db.query(o.user, `update businesses set quote_prefix = 'EST'`);
  const q2 = (
    await db.query(o.user, `insert into quotations (business_id, customer_id, valid_until) values ($1, $2, current_date + 7) returning number`, [o.business, customer])
  )[0];
  assert.equal(q1.number, 'QT-0001');
  assert.equal(q2.number, 'EST-0002');
  const invNumbers = (await db.sql(`select number from invoices order by number`)).map((r) => r.number);
  assert.deepEqual(invNumbers, [...new Set(invNumbers)]);
  assert.ok(invNumbers.every((n) => /^INV-\d{4}$/.test(n)));
});

test('a deleted draft does not free its number', async () => {
  const a = await newInvoice();
  await db.query(o.user, `delete from invoices where id = $1`, [a.id]);
  const b = await newInvoice();
  assert.notEqual(a.number, b.number);
});

test('only draft invoices can be deleted', async () => {
  const inv = await newInvoice({ status: 'issued' });
  assert.equal((await db.query(o.user, `delete from invoices where id = $1 returning id`, [inv.id])).length, 0);
});

test('payments: only on issued invoices and never more than is owed', async () => {
  const draft = await newInvoice();
  await rejects(
    db.query(o.user, `insert into payments (business_id, invoice_id, amount) values ($1, $2, 100)`, [o.business, draft.id]),
    /issued invoices/,
  );
  const inv = await newInvoice({ status: 'issued' }); // total 10000
  await db.query(o.user, `insert into payments (business_id, invoice_id, amount) values ($1, $2, 6000)`, [o.business, inv.id]);
  await rejects(
    db.query(o.user, `insert into payments (business_id, invoice_id, amount) values ($1, $2, 4000.01)`, [o.business, inv.id]),
    /more than the 4000/,
  );
  const p = (
    await db.query(o.user, `insert into payments (business_id, invoice_id, amount) values ($1, $2, 4000) returning recorded_by`, [o.business, inv.id])
  )[0];
  assert.equal(p.recorded_by, o.member);
  await rejects(
    db.query(o.user, `insert into payments (business_id, invoice_id, amount) values ($1, $2, -5)`, [o.business, inv.id]),
    /check constraint/,
  );
});

test('invoice status rules', async () => {
  const inv = await newInvoice({ status: 'issued' });
  await rejects(db.query(o.user, `update invoices set status = 'draft' where id = $1`, [inv.id]), /back to draft/);
  await rejects(db.query(o.user, `update invoices set status = 'paid' where id = $1`, [inv.id]), /check constraint/);
  await db.query(o.user, `insert into payments (business_id, invoice_id, amount) values ($1, $2, 1)`, [o.business, inv.id]);
  await rejects(db.query(o.user, `update invoices set status = 'cancelled' where id = $1`, [inv.id]), /Remove the payments/);
  await db.query(o.user, `delete from payments where invoice_id = $1`, [inv.id]);
  await db.query(o.user, `update invoices set status = 'cancelled' where id = $1`, [inv.id]);
  await rejects(db.query(o.user, `update invoices set status = 'issued' where id = $1`, [inv.id]), /cannot be reopened/);
});

test('expenses are signed by whoever adds them', async () => {
  const e = (
    await db.query(o.user, `insert into expenses (business_id, title, amount, category) values ($1, 'Domain', 900, 'hosting') returning by_id`, [o.business])
  )[0];
  assert.equal(e.by_id, o.member);
  await rejects(
    db.query(o.user, `insert into expenses (business_id, title, amount, category) values ($1, 'x', 1, 'snacks')`, [o.business]),
    /check constraint/,
  );
});
