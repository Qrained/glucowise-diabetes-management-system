// Expose only readiness until authentication and role checks are in place.
export default {
  async fetch(request, env) {
    const headers = { "Cache-Control": "no-store" };
    if (new URL(request.url).pathname !== "/api/health") {
      return new Response("Not found", { status: 404, headers });
    }
    if (request.method !== "GET") {
      return new Response(null, { status: 405, headers: { ...headers, Allow: "GET" } });
    }
    try {
      const row = await env.DB.prepare("SELECT 1 AS ok FROM foods LIMIT 1").first();
      if (row?.ok === 1) return Response.json({ ok: true }, { headers });
    } catch {
      // Do not expose database details.
    }
    return Response.json({ ok: false }, { status: 503, headers });
  }
};
