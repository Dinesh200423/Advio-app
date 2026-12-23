import { test } from 'node:test';
import assert from 'node:assert/strict';
import { makeHandler, parseInvite, explainDbError, type InviteDeps } from './handler.ts';

const req = (body: unknown, init: RequestInit = {}) =>
  new Request('http://local/invite-member', {
    method: 'POST',
    headers: { Authorization: 'Bearer user-jwt', 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
    ...init,
  });

function fakeDeps(over: Partial<InviteDeps> = {}) {
  const calls: string[] = [];
  const deps: InviteDeps = {
    async addMember(auth, input) {
      calls.push(`add:${auth}:${input.email}:${input.role}`);
      return 'member-1';
    },
    async sendInvite(email) {
      calls.push(`invite:${email}`);
      return 'sent';
    },
    async removeMember(id) {
      calls.push(`remove:${id}`);
    },
    ...over,
  };
  return { deps, calls };
}

test('adds the member as the caller, then sends the invitation', async () => {
  const { deps, calls } = fakeDeps();
  const res = await makeHandler(deps)(req({ name: ' Priya ', email: 'Priya@Example.com ', role: 'staff' }));
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { memberId: 'member-1', invite: 'sent' });
  assert.deepEqual(calls, ['add:Bearer user-jwt:priya@example.com:staff', 'invite:priya@example.com']);
});

test('requires a signed-in caller', async () => {
  const { deps, calls } = fakeDeps();
  const res = await makeHandler(deps)(req({ name: 'A', email: 'a@b.co', role: 'staff' }, { headers: {} }));
  assert.equal(res.status, 401);
  assert.deepEqual(calls, []);
});

test('rejects bad input before touching the database', async () => {
  const { deps, calls } = fakeDeps();
  const handler = makeHandler(deps);
  for (const body of [
    { name: '', email: 'a@b.co', role: 'staff' },
    { name: 'A', email: 'not-an-email', role: 'staff' },
    { name: 'A', email: 'a@b.co', role: 'owner' },
    'nonsense',
  ]) {
    assert.equal((await handler(req(body))).status, 400, JSON.stringify(body));
  }
  assert.deepEqual(calls, []);
});

test('if the email cannot be sent, the member is removed again', async () => {
  const { deps, calls } = fakeDeps({
    async sendInvite() {
      throw new Error('smtp down');
    },
  });
  const res = await makeHandler(deps)(req({ name: 'A', email: 'a@b.co', role: 'manager' }));
  assert.equal(res.status, 502);
  assert.ok(calls.includes('remove:member-1'));
});

test('an existing login is fine: they are linked, no email needed', async () => {
  const { deps } = fakeDeps({ sendInvite: async () => 'exists' });
  const res = await makeHandler(deps)(req({ name: 'A', email: 'a@b.co', role: 'staff' }));
  assert.deepEqual(await res.json(), { memberId: 'member-1', invite: 'exists' });
});

test('database refusals become clear messages', async () => {
  assert.equal(explainDbError('You cannot add someone with this role').status, 403);
  assert.equal(explainDbError('The workspace is locked').status, 403);
  assert.equal(explainDbError('duplicate key value violates unique constraint "members_email_per_business"').status, 409);
  const { deps } = fakeDeps({
    async addMember() {
      throw explainDbError('You cannot add someone with this role');
    },
  });
  const res = await makeHandler(deps)(req({ name: 'A', email: 'a@b.co', role: 'admin' }));
  assert.equal(res.status, 403);
  assert.match((await res.json()).error, /cannot add/);
});

test('parseInvite trims and lowercases', () => {
  assert.deepEqual(parseInvite({ name: ' A ', email: ' X@Y.CO ', role: 'admin', phone: ' 98 ' }), {
    name: 'A',
    email: 'x@y.co',
    role: 'admin',
    phone: '98',
  });
});
