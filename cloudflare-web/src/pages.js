import {shell,home,plot} from './layout.js';
import screens from './screens.js';

const queries = {
  patients: `SELECT u.full_name,u.email,u.phone,p.gender,date(u.created_at,'+8 hours') day
    FROM users u LEFT JOIN patient_onboarding p ON p.user_id=u.id
    WHERE u.role='patient' ORDER BY u.created_at DESC,u.id DESC`,
  nutritionists: `SELECT u.full_name,u.email,u.phone,n.gender,n.qualification,u.application_status,date(u.created_at,'+8 hours') day
    FROM users u LEFT JOIN nutritionists n ON n.user_id=u.id
    WHERE u.role='nutritionist' AND u.application_status='approved' ORDER BY u.created_at DESC,u.id DESC`,
  applications: `SELECT full_name,email,phone,gender,qualification,application_status,date(created_at,'+8 hours') day
    FROM nutritionist_applications ORDER BY created_at DESC,id DESC`,
  reports: `SELECT strftime('%Y-%m',created_at,'+8 hours') month,application_status,count(*) n
    FROM nutritionist_applications GROUP BY month,application_status`
};

const css = `
.table-card-body{overflow:auto}.data-table{min-width:720px}.data-table td{overflow-wrap:anywhere}
#pager{display:flex;align-items:center;justify-content:flex-end;gap:12px;padding:16px;font-size:13px}
#pager button{background:white;border:1px solid #dbe1e9;border-radius:7px;padding:8px;cursor:pointer}
#pager button:disabled{opacity:.5;cursor:default}
#tableBody .empty{text-align:center;color:#64748b;padding:42px 10px}
@media(max-width:900px){.main-content,.dashboard-content,.filter-field,.filter-group,.stat-card,.chart-card{min-width:0}
.filter-grid,.filters-grid,.dashboard-grid,.stats-grid{grid-template-columns:minmax(0,1fr)!important}
.actions-bar,.actions-left,.status-tabs,.filter-row{flex-wrap:wrap;gap:10px}.dashboard-content{padding:16px}
.filter-container input,.filter-container select{max-width:100%}.status-tab{min-width:110px}}
@media print{.sidebar,.unified-header,.filter-container,.actions-left,#pager{display:none!important}
.main-content{margin:0!important;padding:0!important}.table-card-body,.table-card{overflow:visible}
.data-table{min-width:0;width:100%}.data-table td,.data-table th{padding:4px;font-size:9pt;white-space:normal}}
`;

const directory = String.raw`function directory(rows, page){
  const el=id=>document.getElementById(id);
  const inputs=['searchInput','genderFilter','dateFrom','dateTo'].map(el);
  const tabs=[...document.querySelectorAll('[data-status]')];
  let status=tabs.find(t=>t.dataset.status===new URLSearchParams(location.search).get('status'))?.dataset.status||'all';
  const columns=page==='patients'?['full_name','email','phone','gender','day']:
    ['full_name','gender','email','phone','qualification','application_status','day'];
  let offset=0, data=[];
  function values(row,i){return [i+1,...columns.map(key=>row[key]||'—')]}
  function draw(print=false){
    const body=el('tableBody');
    body.replaceChildren();
    const start=print?0:offset;
    data.slice(start,print?undefined:start+10).forEach((row,i)=>{
      const tr=body.insertRow();
      for(const value of values(row,start+i))tr.insertCell().textContent=value;
    });
    if(!data.length){
      const cell=body.insertRow().insertCell();
      cell.colSpan=columns.length+1;
      cell.className='empty';
      cell.textContent=inputs[2].value && inputs[3].value && inputs[2].value>inputs[3].value?
        'Start date must be on or before end date.':rows.length?'No matching records.':'No '+page+' yet.';
    }
    el('prev').disabled=!offset;
    el('next').disabled=offset+10>=data.length;
    el('range').textContent=data.length?(offset+1)+'–'+Math.min(offset+10,data.length)+' of '+data.length:'0 results';
    el('totalCount').textContent=data.length;
  }
  function filter(){
    const [q,gender,from,to]=inputs.map(i=>i.value.trim().toLowerCase());
    const matches=rows.filter(r=>(!gender||r.gender?.toLowerCase()===gender)&&(!from||r.day>=from)&&(!to||r.day<=to)&&
      [r.full_name,r.email,r.phone,r.qualification].some(v=>String(v||'').toLowerCase().includes(q)));
    for(const t of tabs){
      const k=t.dataset.status;
      t.classList.toggle('active',k===status);
      t.querySelector('.status-count').textContent=matches.filter(r=>k==='all'||r.application_status===k).length;
    }
    data=matches.filter(r=>status==='all'||r.application_status===status);
    offset=0;draw();
  }
  for(const t of tabs)t.onclick=()=>{status=t.dataset.status;filter()};
  inputs.forEach(i=>i.oninput=filter);
  el('prev').onclick=()=>{offset-=10;draw()};
  el('next').onclick=()=>{offset+=10;draw()};
  el('clearFilters').onclick=()=>{inputs.forEach(i=>i.value='');status='all';filter()};
  el('printReport').onclick=()=>window.print();
  window.onbeforeprint=()=>draw(true);
  window.onafterprint=()=>draw();
  el('exportToCSV').onclick=()=>{
    const quote=v=>'"'+String(v).replace(/^[\s]*[=+@-]/,"'$&").replaceAll('"','""')+'"';
    const lines=[[...document.querySelectorAll('thead th')].map(th=>th.textContent),...data.map(values)];
    const a=document.createElement('a');
    a.href=URL.createObjectURL(new Blob(['\ufeff'+lines.map(row=>row.map(quote).join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'}));
    a.download=page+'.csv';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000);
  };
  filter();
}

`;
const reports = String.raw`function reports(data,patients,nutritionists){
  const now=new Date(Date.now()+28800000);
  const months=Array.from({length:12},(_,i)=>new Date(Date.UTC(now.getUTCFullYear(),now.getUTCMonth()-11+i,1)).toISOString().slice(0,7));
  const totals=months.map(m=>data.reduce((n,r)=>n+(r.month===m?r.n:0),0));
  for(const canvas of document.querySelectorAll('canvas')){
    const roles=canvas.id==='roleChart';
    canvas.setAttribute('aria-label',roles?patients+' patients, '+nutritionists+' nutritionists':months.map((m,i)=>m+' '+totals[i]).join(', '));
    function draw(){
      const w=canvas.parentElement.clientWidth-40,h=220;
      if(w<40)return;
      canvas.width=w;canvas.height=h;
      const c=canvas.getContext('2d');c.textAlign='center';c.fillStyle='#64748b';c.font='12px Inter, sans-serif';
      if(roles){
        const total=patients+nutritionists;
        if(!total)return c.fillText('No registrations yet.',w/2,110);
        let a=-Math.PI/2;
        for(const [n,color,label,x] of [[patients,'#2563eb','Patients',-50],[nutritionists,'#059669','Nutritionists',45]]){
          c.strokeStyle=c.fillStyle=color;c.lineWidth=28;c.beginPath();c.arc(w/2,95,65,a,a+=Math.PI*2*n/total);c.stroke();
          c.fillText(label,w/2+x,203);
        }
      }else{
        const max=Math.max(...totals);
        if(!max)return c.fillText('No applications in the last 12 months.',w/2,110);
        totals.forEach((n,i)=>{
          const x=(i+.5)*w/12,y=180-150*n/max;
          c.fillStyle='#2563eb';c.fillRect(x-w/45,y,w/22,180-y);
          c.fillStyle='#475569';c.fillText(n,x,y-6);
          if(w>440||i%2===0)c.fillText(months[i].slice(5)+'/'+months[i].slice(2,4),x,205);
        });
      }
    }
    draw();window.addEventListener('resize',draw);
  }
}

`;
export async function view(db,page,counts){
  const screen=screens[page];
  const rows=queries[page]?(await db.prepare(queries[page]).all()).results:[];
  const json=JSON.stringify(rows).replaceAll('<','\\u003c').replace(/\{\{/g,'\\u007b\\u007b');
  const script=!screen?plot:page==='settings'?'':page==='reports'?
    '('+reports+')('+json+','+counts.patients+','+counts.nutritionists+');':
    '('+directory+')('+json+',"'+page+'");';
  const html=shell.replace('{{css}}',()=>css+(screen?.css||'')).replace('{{body}}',()=>screen?.body||home)
    .replace('{{script}}',()=>script).replace('class="nav-item active"','class="nav-item"')
    .replace('href="/'+page+'" class="nav-item"','href="/'+page+'" class="nav-item active" aria-current="page"')
    .replace('GlucoWise Admin Dashboard','GlucoWise Admin · '+page[0].toUpperCase()+page.slice(1));
  return {html,rejected:rows.reduce((n,r)=>n+(r.application_status==='rejected'?r.n||1:0),0)};
}
