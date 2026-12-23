import { dashboard } from './dashboard.js';
import { createRemoteJWKSet, jwtVerify, errors } from 'jose';

let cached;
function keys(issuer) {
  if (cached?.issuer !== issuer) {
    cached = { issuer, get: createRemoteJWKSet(new URL(issuer + '/cdn-cgi/access/certs')) };
  }
  return cached.get;
}
function reply(body, status = 200, extra = {}) {
  return Response.json(body, { status, headers: { 'Cache-Control': 'no-store', ...extra } });
}

// Supply a local key resolver only in unit tests.
export function createWorker(resolve = keys) {
  return { async fetch(request, env) {
    const path = new URL(request.url).pathname;
    const page = path === '/' ? 'dashboard' : ['dashboard','patients','nutritionists','reports','applications','settings'].find(name=>path==='/'+name);
    if (!page && !['/api/health', '/api/admin/summary'].includes(path)) return reply({ok:false}, 404);
    if (request.method !== 'GET') return reply({ok:false}, 405, {Allow:'GET'});
    try {
      if (path === '/api/health') {
        const row = await env.DB.prepare('SELECT 1 AS ok FROM foods LIMIT 1').first();
        return row?.ok === 1 ? reply({ok:true}) : reply({ok:false}, 503);
      }
      const { ACCESS_ISSUER: issuer, ACCESS_AUD: audience } = env;
      if (!/^https:\/\/[a-z0-9-]+\.cloudflareaccess\.com$/.test(issuer) || !audience)
        return reply({ok:false}, 503);
      const token = request.headers.get('Cf-Access-Jwt-Assertion');
      if (!token) return reply({ok:false}, 401);
      const { payload } = await jwtVerify(token, resolve(issuer), {
        issuer, audience, algorithms:['RS256'], requiredClaims:['exp','iat','sub','email']
      });
      if (payload.type !== 'app' || typeof payload.email !== 'string' || !payload.email.trim())
        return reply({ok:false}, 401);
      const result = await env.DB.prepare(`
        SELECT (SELECT COUNT(*) FROM users WHERE role='patient') AS patients,
               (SELECT COUNT(*) FROM users WHERE role='nutritionist' AND application_status='approved') AS nutritionists,
               (SELECT COUNT(*) FROM nutritionist_applications WHERE application_status='pending') AS pendingApplications
        FROM users WHERE email=? AND role='admin' AND application_status='approved' LIMIT 1
      `).bind(payload.email).first();
      if (!result) return reply({ok:false}, 403);
      const counts = {...result,totalUsers:result.patients+result.nutritionists};
      return page ? await dashboard(env.DB,payload.email,counts,page) : reply(counts);
    } catch (e) {
      return reply({ok:false}, e instanceof errors.JOSEError && !(e instanceof errors.JWKSTimeout) ? 401 : 503);
    }
  }};
}
export default createWorker();
