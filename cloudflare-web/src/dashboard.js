import template from './template.js';

const escape = value => String(value ?? '').replace(/[&<>"']/g, c =>
  ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));

export async function dashboard(db, email, counts) {
  const [events, pending, series, patients, nutritionists, applications] = await db.batch([
    db.prepare(`SELECT action_type,description,datetime(created_at,'+8 hours') AS stamp
      FROM activities ORDER BY created_at DESC,id DESC LIMIT 50`),
    db.prepare(`SELECT full_name,date(created_at,'+8 hours') AS day
      FROM nutritionist_applications WHERE application_status='pending'
      ORDER BY created_at DESC,id DESC LIMIT 5`),
    db.prepare(`SELECT date(created_at,'+8 hours') AS day, role, count(*) AS n
      FROM users WHERE (role='patient' OR (role='nutritionist' AND application_status='approved'))
      AND created_at >= datetime('now','-13 months') GROUP BY day,role`),
    db.prepare("SELECT full_name,date(created_at,'+8 hours') AS day FROM users WHERE role='patient' ORDER BY created_at DESC,id DESC LIMIT 50"),
    db.prepare("SELECT full_name,date(created_at,'+8 hours') AS day FROM users WHERE role='nutritionist' AND application_status='approved' ORDER BY created_at DESC,id DESC LIMIT 50"),
    db.prepare("SELECT full_name,application_status,date(created_at,'+8 hours') AS day FROM nutritionist_applications ORDER BY created_at DESC,id DESC LIMIT 50")
  ]);
  const nonce = crypto.randomUUID();
  const list = (data,label) => data?.results.length
    ? '<small>Latest 50 · Malaysia time</small>' + data.results.map(row =>
      `<p>${escape(row.full_name || label)} · ${escape(row.day)} ${escape(row.application_status)}</p>`).join('')
    : `<p>No ${label} yet.</p>`;
  const fields = { ...counts, nonce, email:escape(email),
    badge:counts.pendingApplications ? `<span class="badge">${counts.pendingApplications}</span>` : '',
    patientRows:list(patients,'patients'), nutritionistRows:list(nutritionists,'approved nutritionists'),
    applicationRows:list(applications,'applications'),
    series:JSON.stringify(series.results).replaceAll('<','\\u003c'),
    events:events.results.map(({action_type,description,stamp}) => {
      const kind = /reject/i.test(action_type) ? 'rejected' : /approv/i.test(action_type) ? 'approved'
        : /application/i.test(action_type) ? 'application' : /regist/i.test(action_type) ? 'registration' : 'other';
      return `<div class="activity-item" data-kind="${kind}" data-day="${escape(stamp?.slice(0,10))}">
        <div class="activity-icon">${({approved:'✓',rejected:'×',registration:'+',application:'▤',other:'•'})[kind]}</div>
        <div class="activity-content"><div class="activity-text">${escape(description || action_type)}</div>
        <div class="activity-time">${escape(stamp)} MYT</div></div></div>`;
    }).join(''),
    pending:pending.results.map(row => `<div class="application-item"><strong>${escape(row.full_name)}</strong>
      <span class="application-date">${escape(row.day)}</span></div>`).join('') ||
      '<p class="activity-empty">No pending applications</p>'
  };
  const html = template.replace(/\{\{(\w+)\}\}/g, (_,key)=>fields[key]);
  return new Response(html,{headers:{
    'Content-Type':'text/html; charset=utf-8','Cache-Control':'private, no-store',
    'Referrer-Policy':'no-referrer','X-Content-Type-Options':'nosniff',
    'Content-Security-Policy':`default-src 'none'; img-src data:; font-src data:; script-src 'nonce-${nonce}'; style-src 'nonce-${nonce}'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'`
  }});
}
