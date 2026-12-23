// Adds someone to the caller's team and emails them an invitation.
//
// The permission check happens in the database: invite_member() runs with the caller's own login,
// so an owner can add admins, managers and staff, an admin can add managers and staff, and nobody
// else can add anyone. Only after that succeeds is the admin API used to send the email.

import { HttpError, json, toResponse, corsHeaders } from '../_shared/http.ts';

export type InviteInput = { name: string; email: string; role: string; phone?: string };

export interface InviteDeps {
  /** Calls invite_member() as the signed-in caller. Returns the new member id. */
  addMember(authHeader: string, input: InviteInput): Promise<string>;
  /** Sends the invitation email. Resolves "exists" if the address already has a login. */
  sendInvite(email: string, name: string): Promise<'sent' | 'exists'>;
  /** Undoes addMember when the email could not be sent. */
  removeMember(memberId: string): Promise<void>;
}

const roles = new Set(['admin', 'manager', 'staff']);
const emailPattern = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

export function parseInvite(body: unknown): InviteInput {
  if (typeof body !== 'object' || body === null) throw new HttpError(400, 'Send a name, email and role.');
  const b = body as Record<string, unknown>;
  const name = typeof b.name === 'string' ? b.name.trim() : '';
  const email = typeof b.email === 'string' ? b.email.trim().toLowerCase() : '';
  const role = typeof b.role === 'string' ? b.role : '';
  const phone = typeof b.phone === 'string' ? b.phone.trim() : '';
  if (name.length < 1 || name.length > 120) throw new HttpError(400, 'Enter their name.');
  if (!emailPattern.test(email) || email.length > 254) throw new HttpError(400, 'Enter a valid email address.');
  if (!roles.has(role)) throw new HttpError(400, 'Choose admin, manager or staff.');
  if (phone.length > 32) throw new HttpError(400, 'The phone number is too long.');
  return { name, email, role, phone };
}

/** Turns a database error from invite_member() into a message for the person. */
export function explainDbError(message: string): HttpError {
  if (/cannot add someone with this role/i.test(message)) {
    return new HttpError(403, 'You cannot add someone with this role.');
  }
  if (/locked/i.test(message)) return new HttpError(403, 'Your workspace is locked. Renew the plan first.');
  if (/not a member/i.test(message)) return new HttpError(403, 'You are not part of a business yet.');
  if (/duplicate key|members_email_per_business/i.test(message)) {
    return new HttpError(409, 'Someone with this email is already on your team.');
  }
  return new HttpError(400, 'They could not be added. Check the details and try again.');
}

export function makeHandler(deps: InviteDeps) {
  return async (req: Request): Promise<Response> => {
    if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
    try {
      if (req.method !== 'POST') throw new HttpError(405, 'Use POST.');
      const auth = req.headers.get('Authorization') ?? '';
      if (!/^Bearer\s+\S+/.test(auth)) throw new HttpError(401, 'Sign in first.');
      const input = parseInvite(await req.json().catch(() => null));

      const memberId = await deps.addMember(auth, input);
      let invite: 'sent' | 'exists';
      try {
        invite = await deps.sendInvite(input.email, input.name);
      } catch (e) {
        await deps.removeMember(memberId);
        throw e instanceof HttpError ? e : new HttpError(502, 'The invitation email could not be sent. Try again.');
      }
      return json(200, { memberId, invite });
    } catch (e) {
      return toResponse(e);
    }
  };
}
