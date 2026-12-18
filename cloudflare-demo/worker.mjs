// Portfolio only. Return only seeded fictional identities, never credentials or clinical data.
export default {
  async fetch(request, env) {
    if (new URL(request.url).pathname !== '/api/overview') return new Response('Not found',{status:404})
    if (request.method !== 'GET') return new Response(null,{status:405,headers:{Allow:'GET'}})
    try {
      const {results} = await env.DB.prepare(`
        SELECT u.id, u.full_name AS name, u.role, date(u.created_at) AS registered,
          coalesce(p.gender,a.gender) AS gender, a.qualification, a.application_status AS status
        FROM users u
        LEFT JOIN patient_onboarding p ON u.id=p.user_id
        LEFT JOIN nutritionist_applications a ON u.id=a.user_id
        WHERE u.email LIKE '%@example.invalid' AND u.full_name LIKE 'Demo %'
        ORDER BY u.created_at DESC LIMIT 50`).all()
      return Response.json(results,{headers:{'Cache-Control':'no-store'}})
    } catch {
      return Response.json({error:'Demo data unavailable. Check the D1 binding and migration.'},{status:503})
    }
  }
}
