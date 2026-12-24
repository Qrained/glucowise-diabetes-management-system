import {shell,pageShell,home,plot} from './layout.js';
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

const directoryStyles = String.raw`
/* Keep the directory grid stable when a search changes the row count. */
@media screen {
 html{scrollbar-gutter:stable}
 .table-card-body{min-width:0;overflow-x:auto}
 .table-card-body table.data-table{table-layout:fixed;width:100%;min-width:1190px}
 .table-card-body #patientsTable{min-width:940px}
 .table-card-body .data-table :is(th,td){padding:10px 14px;white-space:normal;overflow-wrap:anywhere;text-align:left}
 .table-card-body .data-table th{white-space:nowrap;font:600 12px/19px Inter,sans-serif;letter-spacing:.02em;text-transform:uppercase}
 .table-card-body .data-table td[colspan]{text-align:center}
 #patientsTable th:nth-child(1){width:60px!important}
 #patientsTable th:nth-child(2){width:21%!important}
 #patientsTable th:nth-child(3){width:auto!important}
 #patientsTable th:nth-child(4){width:15%!important}
 #patientsTable th:nth-child(5){width:11%!important}
 #patientsTable th:nth-child(6){width:140px!important}
 #patientsTable th:nth-child(7){width:100px!important}
 #nutritionistsTable th:nth-child(1){width:60px!important}
 #nutritionistsTable th:nth-child(2){width:14%!important}
 #nutritionistsTable th:nth-child(3){width:9%!important}
 #nutritionistsTable th:nth-child(4){width:auto!important}
 #nutritionistsTable th:nth-child(5){width:11%!important}
 #nutritionistsTable th:nth-child(6){width:15%!important}
 #nutritionistsTable th:nth-child(7){width:120px!important}
 #nutritionistsTable th:nth-child(8){width:140px!important}
 #nutritionistsTable th:nth-child(9){width:100px!important}
 #applicationsTable th:nth-child(1){width:60px!important}
 #applicationsTable th:nth-child(2){width:14%!important}
 #applicationsTable th:nth-child(3){width:9%!important}
 #applicationsTable th:nth-child(4){width:auto!important}
 #applicationsTable th:nth-child(5){width:11%!important}
 #applicationsTable th:nth-child(6){width:15%!important}
 #applicationsTable th:nth-child(7){width:120px!important}
 #applicationsTable th:nth-child(8){width:140px!important}
 #applicationsTable th:nth-child(9){width:120px!important}
}

@media screen and (max-width:1550px){
 .table-card-body table.data-table{min-width:960px}
 .table-card-body #patientsTable{min-width:800px}
 .table-card-body .data-table :is(th,td){padding-inline:8px}
 .table-card-body #nutritionistsTable thead tr th:nth-child(7),.table-card-body #applicationsTable thead tr th:nth-child(7){width:100px!important}
 .table-card-body :is(#nutritionistsTable,#applicationsTable,#patientsTable) thead tr th:first-child{width:44px!important}
 .table-card-body :is(#nutritionistsTable,#applicationsTable,#patientsTable) thead tr th:nth-last-child(2){width:112px!important}
 .table-card-body :is(#nutritionistsTable,#applicationsTable,#patientsTable) thead tr th:last-child{width:85px!important}
}
.gw-view{border:0;padding:6px 10px;border-radius:8px;background:#edf3fa;color:#254569;font:600 14px Inter,sans-serif;cursor:pointer}
.gw-detail dl{display:grid;grid-template-columns:max-content 1fr;gap:8px 16px;padding:10px}
.gw-detail dt{font-weight:600}
@media print{.gw-view,.gw-detail,.data-table th:last-child,.data-table tr:not(.gw-detail) td:last-child:not([colspan]){display:none}}

.fa-download:before{content:"\f019"}
.fa-print:before{content:"\f02f"}
.gw-actions .btn{border:0;box-shadow:none;letter-spacing:normal;text-transform:none}
.gw-actions .btn i{margin:0}
.dashboard-grid:has([data-pref]){display:block}
.dashboard-grid:has([data-pref])>.stat-card{padding:24px}
.dashboard-grid:has([data-pref]) .access-info{margin-top:16px;font-size:16px}
.data-table th:first-child{width:60px}
.data-table th:last-child{width:140px}
#roleChart,#trendsChart{display:block;max-width:100%;margin:auto}
@media print{.gw-actions,.sidebar-overlay,.pref-note{display:none!important}.chart-card,.stats-grid,.full-width-section{break-inside:avoid}.dashboard-content{padding:0!important}}
.dashboard-content .gw-filter{margin:20px 0 24px;padding:24px;background:white;border:1px solid #e5e7eb;border-radius:12px;box-shadow:0 2px 4px #00000009}
.gw-filter .filter-grid{display:grid;grid-template-columns:minmax(180px,1fr) 150px 152px 152px 100px;align-items:end;gap:12px}
.gw-filter .filter-field{display:flex;flex-direction:column;gap:6px;min-width:0;position:relative;grid-column:auto}
.gw-filter .filter-label{margin:0;font:600 12px/18px Inter,sans-serif;letter-spacing:.5px;text-transform:uppercase;color:#6b7280}
.gw-filter .filter-field :is(input,select){box-sizing:border-box;height:40px;min-width:0;width:100%;border-radius:8px;padding:0 12px;border:1px solid #d1d5db;background:white;color:#111827;font:400 14px Inter,sans-serif}
.gw-filter .filter-field #searchInput{padding-left:40px}
.gw-filter .search-field .fa-search{position:absolute;left:12px;bottom:12px;top:auto;transform:none;color:#9ca3af;font-size:16px}
.gw-filter #clearFilters,.gw-actions .btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;padding:0 16px;height:36px;font:600 14px Inter,sans-serif;border:none;border-radius:8px;cursor:pointer;white-space:nowrap}
.gw-filter #clearFilters{width:100%;background:#fef3c7;color:#92400e}
.gw-actions,.gw-actions .actions-left{display:flex;gap:12px;align-items:center;flex-wrap:wrap}
.gw-actions{justify-content:space-between;margin:20px 0;flex-direction:row;align-items:center}.gw-actions .actions-left{justify-content:flex-start;flex-direction:row}
.gw-actions #exportToCSV{background:#3b82f6;color:white}
.gw-actions #printReport,.gw-actions .count-badge{background:#f3f4f6;color:#374151}
.gw-actions .count-badge{font:600 14px/22px Inter,sans-serif;padding:8px 16px;border-radius:8px}
.gw-actions button:hover,.gw-filter button:hover{filter:brightness(.95)}
.pref-note{position:fixed;bottom:24px;left:50%;transform:translateX(-50%);background:#142f51;color:white;padding:12px 18px;border-radius:9px;z-index:5000;font-size:14px}
@media(max-width:1200px){.gw-filter .filter-grid{grid-template-columns:1fr 160px 160px 100px!important}.gw-filter .search-field{grid-column:1/-1}}
@media(max-width:980px){.gw-filter .filter-grid{grid-template-columns:1fr 1fr!important}.gw-filter #clearFilters{grid-column:1/-1}.gw-filter .filter-field:nth-child(2){grid-column:1/-1}}
@media(max-width:560px){.dashboard-content .gw-filter{padding:16px}.gw-filter .filter-grid{grid-template-columns:1fr!important}.gw-actions .actions-left{display:grid;grid-template-columns:1fr 1fr;width:100%}.gw-actions .btn{font-size:12px;padding:0 6px}}
`;
const preferences = String.raw`{
 const prefix='gw.admin.';
 const get=k=>{try{return localStorage.getItem(prefix+k)}catch{return null}};
 const save=(k,v)=>{try{localStorage.setItem(prefix+k,v);return true}catch{return false}};
 const enabled=k=>get(k)!=='off';
 const note=text=>{
   document.querySelector('.pref-note')?.remove();
   const p=document.createElement('div');p.className='pref-note';p.role='status';p.textContent=text;
   document.body.append(p);setTimeout(()=>p.remove(),3500);
 };
 const updateBadge=()=>{const b=document.querySelector('.sidebar .badge');if(b)b.hidden=!enabled('badge')};
 updateBadge();
 let last=Date.now();
 const touch=()=>{last=Date.now();save('last',String(last))};
 function check(){
   if(enabled('timeout')&&Date.now()-Math.max(last,Number(get('last'))||0)>=1200000){
     location.replace('/cdn-cgi/access/logout');return false;
   }
   return true;
 }
 touch();
 setInterval(check,5000);
 for(const event of ['pointerdown','keydown','scroll','pointermove'])addEventListener(event,()=>{
   if(Date.now()-last>1000&&check())touch();
 },{passive:true});
 document.addEventListener('visibilitychange',()=>{if(!document.hidden)check()});
 for(const input of document.querySelectorAll('[data-pref]')){
   const key=input.dataset.pref;input.checked=enabled(key);
   input.onchange=()=>{
     if(!save(key,input.checked?'on':'off')){input.checked=!input.checked;note('Browser storage is unavailable.');return}
     updateBadge();touch();note('Preference saved in this browser.');
   };
 }
 const decision=document.querySelector('.activity-item[data-kind=approved],.activity-item[data-kind=rejected]');
 if(decision){
   const stamp=decision.querySelector('.activity-time').textContent;
   const previous=get('decision');
   if(previous&&previous!==stamp&&enabled('alerts'))note('Application status updated. See Recent Activity.');
   save('decision',stamp);
 }
}
`;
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
  const head=el('tableBody').closest('table').tHead.rows[0];
  const labels=Array.from(head.cells,c=>c.textContent.trim());
  const action=document.createElement('th');
  action.scope='col';
  action.textContent=page==='applications'?'Actions':'Profile';
  head.append(action);
  let offset=0, data=[];
  function values(row,i){return [i+1,...columns.map(key=>row[key]||'—')]}
  function draw(print=false){
    const body=el('tableBody');
    body.replaceChildren();
    const start=print?0:offset;
    data.slice(start,print?undefined:start+10).forEach((row,i)=>{
      const tr=body.insertRow();
      const cells=values(row,start+i);
      if(row.day)cells[cells.length-1]=new Date(row.day+'T00:00:00Z').toLocaleDateString('en-US',{month:'short',day:'numeric',year:'numeric',timeZone:'UTC'});
      for(const value of cells)tr.insertCell().textContent=value;
      const button=document.createElement('button');
      button.className='gw-view';
      button.textContent='View';
      button.setAttribute('aria-label','View '+(row.full_name||row.email||'details'));
      button.setAttribute('aria-expanded','false');
      tr.insertCell().append(button);
      let detail;
      button.onclick=()=>{
        if(detail){detail.remove();detail=null}
        else{
          detail=document.createElement('tr');
          detail.className='gw-detail';
          const cell=detail.insertCell();
          cell.colSpan=head.cells.length;
          const list=document.createElement('dl');
          labels.forEach((label,index)=>{
            if(index===0)return;
            const dt=document.createElement('dt'),dd=document.createElement('dd');
            dt.textContent=label;dd.textContent=cells[index];list.append(dt,dd);
          });
          cell.append(list);tr.after(detail);
        }
        button.textContent=detail?'Close':'View';
        button.setAttribute('aria-expanded',String(!!detail));
      };
    });
    if(!data.length){
      const cell=body.insertRow().insertCell();
      cell.colSpan=head.cells.length;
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
    const lines=[labels,...data.map(values)];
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
  document.getElementById('printReport').onclick=()=>window.print();
  document.getElementById('exportToCSV').onclick=()=>{
    const summary=Array.from(document.querySelectorAll('.summary-list li'),li=>[li.querySelector('.label').textContent.trim(),li.querySelector('.value').textContent.trim()]);
    const lines=[['Metric','Count'],...summary,[],['Month','Applications submitted'],...months.map((m,i)=>[m,totals[i]])];
    const link=document.createElement('a');
    link.href=URL.createObjectURL(new Blob([lines.map(row=>row.join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'}));
    link.download='glucowise-summary.csv';link.click();setTimeout(()=>URL.revokeObjectURL(link.href),1000);
  };
  for(const canvas of document.querySelectorAll('canvas')){
    const roles=canvas.id==='roleChart';
    canvas.setAttribute('aria-label',roles?patients+' patients, '+nutritionists+' nutritionists':months.map((m,i)=>m+' '+totals[i]).join(', '));
    function draw(){
      const w=canvas.parentElement.clientWidth-48,h=300;
      if(w<40)return;
      canvas.width=w;canvas.height=h;
      const c=canvas.getContext('2d');c.textAlign='center';c.fillStyle='#64748b';c.font='12px Inter, sans-serif';
      if(roles){
        const total=patients+nutritionists;
        if(!total)return c.fillText('No registrations yet.',w/2,145);
        let a=-Math.PI/2;const radius=Math.min(110,w*.37);
        for(const [n,color,label,x] of [[patients,'#3b82f6','Patients',-80],[nutritionists,'#22c55e','Approved Nutritionists',39]]){
          c.strokeStyle=c.fillStyle=color;c.lineWidth=radius*.42;c.beginPath();c.arc(w/2,134,radius,a,a+=Math.PI*2*n/total);c.stroke();
          c.fillRect(w/2+x-(x<0?37:76),278,12,12);c.fillStyle="#475569";c.fillText(label,w/2+x+6,289);
        }
      }else{
        const max=Math.max(...totals);
        if(!max)return c.fillText('No applications in the last 12 months.',w/2,145);
        totals.forEach((n,i)=>{
          const x=(i+.5)*w/12,y=260-220*n/max;
          c.fillStyle='#2563eb';c.fillRect(x-w/45,y,w/22,260-y);
          c.fillStyle='#475569';c.fillText(n,x,y-6);
          if(w>440||i%2===0)c.fillText(months[i].slice(5)+'/'+months[i].slice(2,4),x,285);
        });
      }
    }
    draw();new ResizeObserver(draw).observe(canvas.parentElement);
  }
}

`;
// Reuse the directory action group so icons, spacing and labels stay in sync.
const buttons=screens.nutritionists.body.match(/<div class="actions-left">[\s\S]*?<\/div>/)[0];
screens.reports.body=screens.reports.body
  .replace('<!-- 3 HORIZONTAL STAT CARDS -->','<div class="actions-bar gw-actions">'+buttons+'</div>')
  .replace('</ul>','</ul><div class="summary-note"><p>Totals include patients and approved nutritionists. Monthly figures show applications submitted over the last 12 months.</p></div>');
screens.settings.body=screens.settings.body.replace(/<button disabled[^>]*>[\s\S]*?<\/button>/,'<p class="access-info">Sign-in managed by Cloudflare Access.</p>')
  .replace('Show pending applications in the sidebar','Show pending application count');
export async function view(db,page,counts){
  const screen=screens[page];
  const rows=queries[page]?(await db.prepare(queries[page]).all()).results:[];
  const json=JSON.stringify(rows).replaceAll('<','\\u003c').replace(/\{\{/g,'\\u007b\\u007b');
  const script=!screen?plot:page==='settings'?'':page==='reports'?
    '('+reports+')('+json+','+counts.patients+','+counts.nutritionists+');':
    '('+directory+')('+json+',"'+page+'");';
  const html=(screen?pageShell:shell).replace('{{css}}',()=>css+(screen?.css||'')+directoryStyles).replace('{{body}}',()=>screen?.body||home)
    .replace('{{script}}',()=>preferences+'\n'+script).replace('class="nav-item active"','class="nav-item"')
    .replace('href="/'+page+'" class="nav-item"','href="/'+page+'" class="nav-item active" aria-current="page"')
    .replace('GlucoWise Admin Dashboard','GlucoWise Admin · '+page[0].toUpperCase()+page.slice(1));
  return {html,rejected:rows.reduce((n,r)=>n+(r.application_status==='rejected'?r.n||1:0),0)};
}
