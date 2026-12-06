import { validID } from './tmdb.mjs';

export function isViewingRequest(body) {
  return Object.keys(body).every(key => ['operation', 'movieID', 'requestID', 'day', 'rating'].includes(key))
    && validID(body.movieID)
    && typeof body.requestID === 'string'
    && /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(body.requestID)
    && typeof body.day === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(body.day)
    && (body.rating === null || Number.isInteger(body.rating) && body.rating >= 1 && body.rating <= 5);
}

export async function logCatalogViewing({ env, request, client, body, actor, signal, reply }) {
  if (!env.admin) return reply(503, { error: 'unavailable' });
  const metadata = await client.details(body.movieID, signal);
  const response = await request(env.url.replace(/\/$/, '') + '/rest/v1/rpc/import_movie_viewing', {
    method: 'POST', redirect: 'error', signal: AbortSignal.any([signal, AbortSignal.timeout(15000)]),
    headers: { apikey: env.admin, Authorization: 'Bearer ' + env.admin, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      actor, viewing_id: body.requestID, provider_id: body.movieID,
      metadata, day: body.day, stars: body.rating,
    }),
  });
  if (!response.ok) {
    const error = await response.json().catch(() => ({}));
    return reply(error.code === '42501' ? 403 : /^(220|23514)/.test(error.code) ? 400 : 503,
      { error: 'viewing_save_failed' });
  }
  return reply(200, { saved: true });
}
