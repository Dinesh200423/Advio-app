// Small helpers shared by the Edge Functions. No Deno- or Node-specific APIs, so the logic that
// uses them can be tested with Node's test runner.

export const corsHeaders: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

export function json(status: number, body: unknown, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', ...corsHeaders, ...extra },
  });
}

/** A failure with a status code and a message that is safe to show the person. */
export class HttpError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

export function toResponse(e: unknown): Response {
  if (e instanceof HttpError) return json(e.status, { error: e.message });
  console.error(e);
  return json(500, { error: 'Something went wrong. Try again in a moment.' });
}
