export default {
  async fetch(request, env) {
    if (new URL(request.url).pathname !== "/api/health") {
      return env.ASSETS.fetch(request);
    }
    const headers = { "Cache-Control": "no-store" };
    if (request.method !== "GET") {
      return new Response(null, { status: 405, headers: { ...headers, Allow: "GET" } });
    }
    try {
      const row = await env.DB.prepare("SELECT 1 AS ok FROM foods LIMIT 1").first();
      if (row?.ok === 1) return Response.json({ ok: true }, { headers });
    } catch {
      // Keep database details out of public responses.
    }
    return Response.json({ ok: false }, { status: 503, headers });
  }
};
