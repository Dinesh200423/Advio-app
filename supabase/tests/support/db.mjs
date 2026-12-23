// A real Postgres (PGlite, in-process) with the Supabase basics and all migrations applied.
// Queries can run as a signed-in person, as the server (service role) or as the database owner.

import { readFile, readdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { join, dirname } from 'node:path';
import { PGlite } from '@electric-sql/pglite';

const here = dirname(fileURLToPath(import.meta.url));
const migrationsDir = join(here, '..', '..', 'migrations');

let cached;
async function loadSql() {
  if (cached) return cached;
  const shim = await readFile(join(here, 'supabase_shim.sql'), 'utf8');
  const files = (await readdir(migrationsDir)).filter((f) => f.endsWith('.sql')).sort();
  const migrations = await Promise.all(
    files.map(async (f) => ({ name: f, sql: await readFile(join(migrationsDir, f), 'utf8') })),
  );
  cached = { shim, migrations };
  return cached;
}

export async function freshDb() {
  const { shim, migrations } = await loadSql();
  const pg = new PGlite();
  await pg.exec(shim);
  for (const m of migrations) {
    try {
      await pg.exec(m.sql);
    } catch (e) {
      throw new Error(`${m.name}: ${e.message}`);
    }
  }
  return new TestDb(pg);
}

class TestDb {
  constructor(pg) {
    this.pg = pg;
  }

  /** Runs SQL as the database owner (bypasses security). For setup and checking results. */
  async sql(text, params = []) {
    return (await this.pg.query(text, params)).rows;
  }

  async one(text, params = []) {
    return (await this.sql(text, params))[0];
  }

  /** Creates a login. Confirmed by default, like a user who clicked the email link. */
  async signUp(email, { confirmed = true, name } = {}) {
    const row = await this.one(
      `insert into auth.users (email, email_confirmed_at, raw_user_meta_data)
       values ($1, case when $2 then now() end, $3) returning id`,
      [email, confirmed, name ? { name } : {}],
    );
    return row.id;
  }

  /** Runs fn inside a transaction as the given user, exactly as the API would. */
  async as(userId, fn) {
    const claims = JSON.stringify({ sub: userId, role: 'authenticated' });
    return this.pg.transaction(async (tx) => {
      await tx.query(`select set_config('request.jwt.claims', $1, true)`, [claims]);
      await tx.exec('set local role authenticated');
      return fn(new Session(tx));
    });
  }

  /** Runs fn as the service role (edge functions with the admin key). */
  async asService(fn) {
    return this.pg.transaction(async (tx) => {
      await tx.query(`select set_config('request.jwt.claims', '{"role":"service_role"}', true)`);
      await tx.exec('set local role service_role');
      return fn(new Session(tx));
    });
  }

  /** Runs fn as a signed-out visitor. */
  async asAnon(fn) {
    return this.pg.transaction(async (tx) => {
      await tx.query(`select set_config('request.jwt.claims', '{"role":"anon"}', true)`);
      await tx.exec('set local role anon');
      return fn(new Session(tx));
    });
  }

  /** Shortcut: one query as a user. */
  async query(userId, text, params = []) {
    return this.as(userId, (s) => s.sql(text, params));
  }

  /** Signs someone up and gives them a business; returns ids. */
  async newBusiness(email = 'owner@example.com', name = 'Orbit Studio') {
    const user = await this.signUp(email);
    const business = await this.as(user, (s) =>
      s.one(`select public.create_business($1, 'Studio', 'Owner Person') as id`, [name]),
    ).then((r) => r.id);
    const member = (await this.one('select id from public.members where user_id = $1', [user])).id;
    return { user, business, member };
  }

  /** Invites and signs up a team member; returns their login and member ids. */
  async addMember(inviter, email, role, name = email.split('@')[0]) {
    const member = (
      await this.as(inviter, (s) =>
        s.one('select public.invite_member($1, $2, $3) as id', [name, email, role]),
      )
    ).id;
    const user = await this.signUp(email);
    return { user, member };
  }

  /** Moves the workspace's clock: sets the subscription as the server would. */
  async setSubscription(business, fields) {
    const keys = Object.keys(fields);
    const sets = keys.map((k, i) => `${k} = $${i + 2}`).join(', ');
    await this.sql(`update public.subscriptions set ${sets} where business_id = $1`, [
      business,
      ...keys.map((k) => fields[k]),
    ]);
  }

  async close() {
    await this.pg.close();
  }
}

class Session {
  constructor(tx) {
    this.tx = tx;
  }
  async sql(text, params = []) {
    return (await this.tx.query(text, params)).rows;
  }
  async one(text, params = []) {
    return (await this.sql(text, params))[0];
  }
}

/** Asserts that a promise fails with a Postgres error whose message matches. */
export async function rejects(promise, pattern) {
  try {
    await promise;
  } catch (e) {
    if (pattern && !pattern.test(e.message)) {
      throw new Error(`Expected error matching ${pattern}, got: ${e.message}`);
    }
    return e;
  }
  throw new Error(`Expected an error${pattern ? ` matching ${pattern}` : ''}, but it succeeded`);
}
