// Deno entry point. Supabase supplies SUPABASE_URL, SUPABASE_ANON_KEY and
// SUPABASE_SERVICE_ROLE_KEY to every function; the admin key never leaves the server.
// Optional: INVITE_REDIRECT_URL, where the invitation link should land (the app's deep link).

import { createClient } from 'npm:@supabase/supabase-js@2';
import { HttpError } from '../_shared/http.ts';
import { explainDbError, makeHandler } from './handler.ts';

const url = Deno.env.get('SUPABASE_URL')!;
const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
});
const redirectTo = Deno.env.get('INVITE_REDIRECT_URL') ?? undefined;

Deno.serve(
  makeHandler({
    async addMember(authHeader, input) {
      const asCaller = createClient(url, anonKey, {
        global: { headers: { Authorization: authHeader } },
        auth: { persistSession: false, autoRefreshToken: false },
      });
      const { data, error } = await asCaller.rpc('invite_member', {
        member_name: input.name,
        member_email: input.email,
        member_role: input.role,
        member_phone: input.phone ?? '',
      });
      if (error) throw explainDbError(error.message);
      return data as string;
    },
    async sendInvite(email, name) {
      const { error } = await admin.auth.admin.inviteUserByEmail(email, { data: { name }, redirectTo });
      if (!error) return 'sent';
      if (error.status === 422 || /already been registered|already registered/i.test(error.message)) {
        return 'exists';
      }
      throw new HttpError(502, 'The invitation email could not be sent. Try again.');
    },
    async removeMember(memberId) {
      await admin.from('members').delete().eq('id', memberId).is('user_id', null);
    },
  }),
);
