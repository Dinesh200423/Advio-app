// Deno entry point. Set the shared secret once:
//   npx supabase secrets set BILLING_WEBHOOK_SECRET=<long random string>
// Deploy with --no-verify-jwt: the provider has no Supabase login; the signature is the check.

import { createClient } from 'npm:@supabase/supabase-js@2';
import { HttpError } from '../_shared/http.ts';
import { makeHandler } from './handler.ts';

const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

Deno.serve(
  makeHandler({
    secret: Deno.env.get('BILLING_WEBHOOK_SECRET') ?? '',
    now: () => Math.floor(Date.now() / 1000),
    async apply(event) {
      const { data, error } = await admin.rpc('apply_billing_event', {
        event_id: event.id,
        event_type: event.type,
        business: event.businessId,
        period_end: event.periodEnd,
        payload: event.payload,
      });
      if (error) {
        if (/Unknown business/.test(error.message)) throw new HttpError(404, 'Unknown business.');
        throw new Error(error.message); // 500, so the provider retries
      }
      return data as 'applied' | 'duplicate';
    },
  }),
);
